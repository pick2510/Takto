#!/usr/bin/env python3
"""Turn a timetable pack into a copy the web version queries over HTTP.

The browser does not download the timetable. SQLite runs in the browser
(sql.js-httpvfs) and fetches only the pages a query needs, with HTTP range
requests. Every request is a network round trip, so the layout puts what one
screen needs into one contiguous place:

- stop_departures: one zlib-compressed block per stop with every trip that
  departs there (Zürich HB, the largest, is about 30 KB);
- pattern_calls: one block per trip pattern with its stops and times, for the
  journey view;
- stop_lines: per stop, the lines that depart there (line, category, type,
  operator), for the connections the journey view shows at each stop;
- stop_words: one row per word of a stop name, carrying the stop itself, so a
  search reads one index range and nothing else;
- stop_geo: stops clustered by 0.02° map squares for "nearby";
- blobs['services']: all service calendars, compressed (loaded once);
- blobs['feature_sets']: the on-board feature sets trips refer to (loaded once);
- stop_occupancy: per stop and day, the occupancy forecast when leaving the stop,
  as [pattern, trip index, level] (level: see build_packs.py). Apart from the
  departures, because a board needs one day of the forecast's two weeks.

A departures entry is [pattern, dep, line, category, type, headsign, start deltas,
calendars, operator, feature set per trip (0: none)]; the last is left out for packs
without features.

The phone pack (build_packs.py) keeps its normalized layout; TimetableDb in
the app reads both (meta.layout = 'web' here).

The file is split into chunks and described by config.json, the format
sql.js-httpvfs reads.

    make_web_db.py switzerland.sqlite[.gz] OUTDIR
"""

from __future__ import annotations

import base64
import gzip
import json
import math
import shutil
import sqlite3
import sys
import tempfile
import zlib
from pathlib import Path

# The browser fetches the file one page per request, and on a phone each request is a round trip of
# about 100 ms: bigger pages make shallower trees and fewer requests. 16 KB halves the waiting
# against 1 KB pages (about 40 instead of 100 requests for search, lines, nearby and two boards),
# at about twice the data; beyond that the extra data costs more than it saves on slow connections.
PAGE_SIZE = 16 * 1024
CHUNK_SIZE = 8 * 1024 * 1024
PREFIX = "db.sqlite."
SUFFIX_LENGTH = 3
GEO_CELLS_PER_DEGREE = 50  # 0.02° squares, about 2.2 km by 1.5 km

SCHEMA = """
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;
CREATE TABLE stops(ref TEXT PRIMARY KEY, id INTEGER NOT NULL, name TEXT NOT NULL,
                   lat REAL NOT NULL, lon REAL NOT NULL) WITHOUT ROWID;
CREATE TABLE stop_words(word TEXT NOT NULL, nlen INTEGER NOT NULL, ref TEXT NOT NULL,
                        name TEXT NOT NULL, lat REAL NOT NULL, lon REAL NOT NULL,
                        PRIMARY KEY(word, nlen, ref)) WITHOUT ROWID;
CREATE TABLE stop_geo(cell INTEGER NOT NULL, ref TEXT NOT NULL, name TEXT NOT NULL,
                      lat REAL NOT NULL, lon REAL NOT NULL, PRIMARY KEY(cell, ref)) WITHOUT ROWID;
CREATE TABLE stop_departures(id INTEGER PRIMARY KEY, data BLOB NOT NULL);
CREATE TABLE pattern_calls(id INTEGER PRIMARY KEY, data BLOB NOT NULL);
CREATE TABLE stop_lines(id INTEGER PRIMARY KEY, data BLOB NOT NULL);
CREATE TABLE blobs(name TEXT PRIMARY KEY, data BLOB NOT NULL);
CREATE TABLE stop_occupancy(id INTEGER NOT NULL, day INTEGER NOT NULL, data BLOB NOT NULL,
                            PRIMARY KEY(id, day)) WITHOUT ROWID;
"""


def geo_cell(lat: float, lon: float) -> int:
    return math.floor(lat * GEO_CELLS_PER_DEGREE) * 100000 + math.floor(lon * GEO_CELLS_PER_DEGREE)


def pack(obj) -> bytes:
    return zlib.compress(json.dumps(obj, separators=(",", ":"), ensure_ascii=False).encode(), 9)


def build(source: Path, out_dir: Path) -> dict:
    with tempfile.TemporaryDirectory() as tmp:
        src_path = Path(tmp) / "src.sqlite"
        if source.suffix == ".gz":
            with gzip.open(source) as f, open(src_path, "wb") as g:
                shutil.copyfileobj(f, g)
        else:
            shutil.copyfile(source, src_path)
        src = sqlite3.connect(src_path)

        dst_path = Path(tmp) / "web.sqlite"
        db = sqlite3.connect(dst_path)
        db.execute(f"PRAGMA page_size = {PAGE_SIZE}")
        db.execute("PRAGMA journal_mode = DELETE")
        db.executescript(SCHEMA)

        meta = dict(src.execute("SELECT key, value FROM meta"))
        meta["layout"] = "web"
        extras = meta.get("extras", "").split()
        db.executemany("INSERT INTO meta VALUES (?, ?)", sorted(meta.items()))

        # Stops: by ref, by word, by map square.
        stops = {}
        for sid, ref, name, norm, lat, lon in src.execute("SELECT id, ref, name, norm, lat, lon FROM stops"):
            stops[sid] = (ref, name, lat, lon)
            db.execute("INSERT INTO stops VALUES (?, ?, ?, ?, ?)", (ref, sid, name, lat, lon))
            for word in set(norm.split()):
                db.execute("INSERT INTO stop_words VALUES (?, ?, ?, ?, ?, ?)", (word, len(norm), ref, name, lat, lon))
            db.execute("INSERT INTO stop_geo VALUES (?, ?, ?, ?, ?)", (geo_cell(lat, lon), ref, name, lat, lon))

        # What a departure shows: line, category, type, destination, operator (for line colours).
        label = {
            pid: (short, cat, typ, head, agency)
            for pid, short, cat, typ, head, agency in src.execute(
                "SELECT p.id, r.short_name, r.category, r.type, p.headsign, r.agency"
                " FROM patterns p JOIN routes r ON r.id = p.route_id"
            )
        }

        # Trips per pattern: start times as deltas (they compress far better), calendars and
        # feature sets.
        trips: dict[int, tuple[list[int], list[int], list[int]]] = {}
        index: dict[tuple[int, int], list[int]] = {}  # (pattern, start) -> trip indexes
        previous: dict[int, int] = {}
        features = "MAX(features)" if "features" in extras else "0"
        for pid, start, svc, feats in src.execute(
            f"SELECT pattern_id, start, service_id, {features} FROM trips"
            " GROUP BY pattern_id, start, service_id ORDER BY pattern_id, start, service_id"
        ):
            deltas, svcs, fs = trips.setdefault(pid, ([], [], []))
            index.setdefault((pid, start), []).append(len(deltas))
            deltas.append(start - previous.get(pid, 0))
            svcs.append(svc)
            fs.append(feats or 0)
            previous[pid] = start

        # Occupancy by pattern and stop: [trip index, day, level] where a level is known.
        occupancy: dict[tuple[int, int], list] = {}
        if "occupancy" in extras:
            for pid, start, day, levels in src.execute(
                "SELECT pattern_id, start, day, levels FROM occupancy ORDER BY pattern_id, day, start"
            ):
                for seq, c in enumerate(levels):
                    if c != "0":
                        for i in index.get((pid, start), ()):
                            occupancy.setdefault((pid, seq), []).append([i, day, int(c, 16)])

        # Journey view: every stop of a pattern, in order.
        calls: dict[int, list] = {}
        for pid, sid, arr, dep in src.execute(
            "SELECT pattern_id, stop_id, arr, dep FROM pattern_stops ORDER BY pattern_id, seq"
        ):
            ref, name, lat, lon = stops[sid]
            calls.setdefault(pid, []).append([ref, name, lat, lon, arr, dep])
        db.executemany("INSERT INTO pattern_calls VALUES (?, ?)", ((pid, pack(c)) for pid, c in sorted(calls.items())))

        # Departures per stop, as the phone query selects them: boarding allowed, not the last stop.
        last_seq = dict(src.execute("SELECT pattern_id, MAX(seq) FROM pattern_stops GROUP BY pattern_id"))
        per_stop: dict[int, list] = {}
        stop_occupancy: dict[tuple[int, int], list] = {}
        for sid, pid, seq, dep in src.execute(
            "SELECT stop_id, pattern_id, seq, dep FROM pattern_stops WHERE board = 1 ORDER BY stop_id, pattern_id, seq"
        ):
            if seq >= last_seq[pid] or pid not in trips:
                continue
            short, cat, typ, head, agency = label[pid]
            deltas, svcs, fs = trips[pid]
            entry = [pid, dep, short, cat, typ, head, deltas, svcs, agency]
            if "features" in extras:
                entry.append(fs)
            per_stop.setdefault(sid, []).append(entry)
            for i, day, level in occupancy.get((pid, seq), ()):
                stop_occupancy.setdefault((sid, day), []).append([pid, i, level])
        db.executemany("INSERT INTO stop_departures VALUES (?, ?)", ((sid, pack(e)) for sid, e in sorted(per_stop.items())))
        db.executemany(
            "INSERT INTO stop_occupancy VALUES (?, ?, ?)", ((sid, day, pack(o)) for (sid, day), o in sorted(stop_occupancy.items()))
        )

        # Lines per stop for the journey view: a few bytes each, so all stops of a journey sit on a
        # few pages instead of one departures block each.
        lines = {
            sid: sorted({(e[2], e[3], e[4], e[8]) for e in entries}, key=repr)  # the app sorts; this keeps builds stable
            for sid, entries in per_stop.items()
        }
        db.executemany(
            "INSERT INTO stop_lines VALUES (?, ?)", ((sid, pack([list(x) for x in l])) for sid, l in sorted(lines.items()))
        )

        # All service calendars in one block: fixed-length bitsets, concatenated.
        services = list(src.execute("SELECT id, bits FROM services ORDER BY id"))
        width = max((len(b) for _, b in services), default=0)
        db.execute(
            "INSERT INTO blobs VALUES ('services', ?)",
            (
                pack(
                    {
                        "width": width,
                        "ids": [i for i, _ in services],
                        "bits": base64.b64encode(b"".join(b.ljust(width, b"\0") for _, b in services)).decode(),
                    }
                ),
            ),
        )
        if "features" in extras:
            sets = {str(i): codes for i, codes in src.execute("SELECT id, codes FROM feature_sets")}
            db.execute("INSERT INTO blobs VALUES ('feature_sets', ?)", (pack(sets),))
        src.close()
        db.commit()
        db.execute("VACUUM")
        db.close()

        out_dir.mkdir(parents=True, exist_ok=True)
        for old in out_dir.glob(PREFIX + "*"):
            old.unlink()
        data = dst_path.read_bytes()

    chunks = 0
    for i in range(0, len(data), CHUNK_SIZE):
        (out_dir / f"{PREFIX}{chunks:0{SUFFIX_LENGTH}d}").write_bytes(data[i : i + CHUNK_SIZE])
        chunks += 1
    created = meta.get("created", "")
    config = {
        "serverMode": "chunked",
        "requestChunkSize": PAGE_SIZE,
        "databaseLengthBytes": len(data),
        "serverChunkSize": CHUNK_SIZE,
        "urlPrefix": PREFIX,
        "suffixLength": SUFFIX_LENGTH,
        # A new timetable gets new URLs, so browsers never mix cached pages of two versions.
        "cacheBust": "".join(c for c in created if c.isalnum()),
    }
    (out_dir / "config.json").write_text(json.dumps(config, indent=1))
    return {"bytes": len(data), "chunks": chunks, "created": created, "stops": len(per_stop)}


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    info = build(Path(sys.argv[1]), Path(sys.argv[2]))
    print(f"{info['bytes'] / 1e6:.1f} MB in {info['chunks']} chunks, {info['stops']} stops with departures "
          f"(timetable {info['created']})")
