#!/usr/bin/env python3
"""Convert the Swiss GTFS static timetable into one compact offline pack for the app.

Output (in --out):
  switzerland.sqlite.gz   all stops and departures in the feed
  manifest.json           what the app reads to download and update the pack

With --occupancy, the occupancy forecast of opentransportdata.swiss (the JSON archive,
dataset occupancy-forecast-json-dataset) is added for the next --occupancy-days days.

Only the Python standard library is used; the GTFS zip is streamed.

Pack schema (SCHEMA_VERSION 2):
  meta(key, value)        name, feed_start, feed_end, created, schema
  stops(id, ref, name, norm, lat, lon)
                          one row per station (platforms are collapsed);
                          ref = id OJP 2.0 understands, e.g. ch:1:sloid:3000
  routes(id, short_name, long_name, category, type, agency)
                          category = route_desc (S, IR, T, B, ...)
  patterns(id, route_id, headsign)
                          one per distinct stop sequence + relative times
  pattern_stops(pattern_id, seq, stop_id, arr, dep, board)
                          arr/dep in seconds relative to the trip start;
                          board = 0 when passengers cannot board there
  trips(pattern_id, service_id, start, features)
                          start = seconds after midnight of the service day;
                          features = feature_sets.id, or NULL
  services(id, bits)      bit i set = runs on feed_start + i days
  feature_sets(id, codes) on-board features as HRDF attribute codes ("WR BZ VR"),
                          from the hints column of the Swiss trips.txt
  occupancy(pattern_id, start, day, levels)
                          expected occupancy when leaving each stop of the trip on
                          feed_start + day: one hex digit per stop, 4 x first class
                          + second class, each 0 unknown, 1 low, 2 medium, 3 high

Packs from before the features and occupancy have neither the column nor the tables:
meta "extras" lists what a pack has ("features occupancy"). The schema number stays 2,
so apps that do not know them keep reading the pack.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import gzip
import hashlib
import io
import json
import os
import re
import shutil
import sqlite3
import sys
import unicodedata
import zipfile

SCHEMA_VERSION = 2

# HRDF attribute codes the app shows (icons in app/lib/ui/train_features.dart); the
# hints column of the Swiss trips.txt has about a hundred more, mostly internal.
FEATURE_CODES = frozenset("WR WS SN FA FZ RZ BZ NF PH R 2 WV FS VR VB VN".split())

# Occupancy forecast levels (SIRI) -> 1 low, 2 medium, 3 high, as Occupancy.fromSiri in the app.
OCCUPANCY_LEVELS = {
    "empty": 1, "manySeatsAvailable": 1, "fewSeatsAvailable": 2, "standingRoomOnly": 3,
    "crushedStandingRoomOnly": 3, "full": 3, "notAcceptingPassengers": 3,
}
PACK_ID = "switzerland"
PACK_NAME = "Schweiz / Suisse / Svizzera"


# ---------------------------------------------------------------- helpers

def open_csv(zf: zipfile.ZipFile, name: str):
    """Iterate rows of a GTFS file inside the zip as dicts. Missing file -> no rows."""
    try:
        raw = zf.open(name)
    except KeyError:
        return iter(())
    return csv.DictReader(io.TextIOWrapper(raw, encoding="utf-8-sig", newline=""))


def parse_time(value: str) -> int:
    """GTFS 'HH:MM:SS' (hours may exceed 24) -> seconds."""
    h, m, s = value.strip().split(":")
    return int(h) * 3600 + int(m) * 60 + int(s)


def parse_date(value: str) -> dt.date:
    return dt.date(int(value[0:4]), int(value[4:6]), int(value[6:8]))


def normalize(name: str) -> str:
    """Lowercase, strip accents and punctuation, for offline search."""
    nfkd = unicodedata.normalize("NFKD", name)
    ascii_ = "".join(c for c in nfkd if not unicodedata.combining(c)).lower()
    return re.sub(r"[^a-z0-9]+", " ", ascii_).strip()


SLOID_RE = re.compile(r"^(ch:1:sloid:\d+)")


def stop_ref(station_id: str) -> str:
    """Station id as OJP 2.0 expects it.

    'Parentch:1:sloid:3000' -> 'ch:1:sloid:3000'; foreign 'Parent8001093' -> '8001093'.
    """
    sid = station_id[len("Parent"):] if station_id.startswith("Parent") else station_id
    m = SLOID_RE.match(sid)
    return m.group(1) if m else sid


def log(msg: str):
    print(msg, file=sys.stderr, flush=True)


# ---------------------------------------------------------------- loading

def load_stops(zf):
    """Return (stop_id -> (name, lat, lon), stop_id -> station id, station id -> UIC number)."""
    info, parent, didok = {}, {}, {}
    for r in open_csv(zf, "stops.txt"):
        try:
            lat, lon = float(r["stop_lat"]), float(r["stop_lon"])
        except (KeyError, ValueError):
            continue
        info[r["stop_id"]] = (r.get("stop_name", "").strip(), lat, lon)
        p = (r.get("parent_station") or "").strip()
        if p:
            parent[r["stop_id"]] = p
        if r.get("didok"):
            didok[r["stop_id"]] = r["didok"].strip()
    station = {sid: (parent[sid] if parent.get(sid) in info else sid) for sid in info}
    # Station rows often lack the number its platforms carry.
    uic = {}
    for sid, st in station.items():
        if sid in didok:
            uic.setdefault(st, didok[sid])
    return info, station, uic


def load_services(zf):
    """Return (feed_start, day_count, service_id -> bitset bytes)."""
    cal = list(open_csv(zf, "calendar.txt"))
    dates = list(open_csv(zf, "calendar_dates.txt"))
    days = [parse_date(r["start_date"]) for r in cal] + [parse_date(r["end_date"]) for r in cal]
    days += [parse_date(r["date"]) for r in dates]
    if not days:
        raise SystemExit("feed has neither calendar.txt nor calendar_dates.txt")
    start, end = min(days), max(days)
    n = (end - start).days + 1
    nbytes = (n + 7) // 8
    cols = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday"]

    bits: dict[str, bytearray] = {}
    for r in cal:
        b = bits.setdefault(r["service_id"], bytearray(nbytes))
        runs = [r[c] == "1" for c in cols]
        s, e = parse_date(r["start_date"]), parse_date(r["end_date"])
        for i in range((s - start).days, (e - start).days + 1):
            if runs[(start + dt.timedelta(days=i)).weekday()]:
                b[i >> 3] |= 1 << (i & 7)
    for r in dates:
        b = bits.setdefault(r["service_id"], bytearray(nbytes))
        i = (parse_date(r["date"]) - start).days
        if r["exception_type"] == "1":
            b[i >> 3] |= 1 << (i & 7)
        elif r["exception_type"] == "2":
            b[i >> 3] &= ~(1 << (i & 7)) & 0xFF
    return start, n, {k: bytes(v) for k, v in bits.items()}


def load_route_agencies(zf):
    """route_id -> agency_id (the operator number the occupancy forecast uses, e.g. "11")."""
    return {r["route_id"]: (r.get("agency_id") or "").strip() for r in open_csv(zf, "routes.txt")}


def load_routes(zf):
    agencies = {r.get("agency_id", ""): r.get("agency_name", "") for r in open_csv(zf, "agency.txt")}
    return {
        r["route_id"]: (
            r.get("route_short_name", "").strip(),
            r.get("route_long_name", "").strip(),
            r.get("route_desc", "").strip(),
            int(r.get("route_type") or 3),
            agencies.get(r.get("agency_id", ""), ""),
        )
        for r in open_csv(zf, "routes.txt")
    }


def load_trips(zf):
    """trip_id -> (route_id, service_id, headsign, train number, feature codes, journey id)."""
    return {
        r["trip_id"]: (
            r["route_id"],
            r["service_id"],
            (r.get("trip_headsign") or "").strip(),
            (r.get("trip_short_name") or "").strip(),
            tuple(sorted(FEATURE_CODES.intersection((r.get("hints") or "").split()))),
            (r.get("original_trip_id") or "").strip(),
        )
        for r in open_csv(zf, "trips.txt")
    }


def agree_on_floor(trips, services):
    """Low-floor instead of "no low floor" where the timetable's own copy of a trip says so.
    trips: {trip id: (line, service id, number, journey, codes)}, where line includes the operator and
    the destination: PostAuto reuses line and train numbers in other regions. Returns {trip id: codes}
    for those to change. PostAuto 217 is in the feed twice every day under the same train number: the planned
    copy (":plan:") has NF, the operator's, which carries the live times, has PH. The buses have
    a low floor."""
    planned: dict[tuple, int] = {}
    for line, service, number, journey, codes in trips.values():
        if number and ":plan:" in journey and "NF" in codes and service in services:
            planned[line, number] = planned.get((line, number), 0) | int.from_bytes(services[service], "little")
    return {
        trip_id: tuple(sorted({"NF" if c == "PH" else c for c in codes}))
        for trip_id, (line, service, number, journey, codes) in trips.items()
        if "PH" in codes and ":plan:" not in journey and service in services
        and planned.get((line, number), 0) & int.from_bytes(services[service], "little")
    }


def floor_not_reported(trips, services):
    """Operators whose buses are "no low floor" (PH) on at least 90 % of their trips, counted per day.
    trips: (operator, service id, codes) of every bus trip. Hardly any operator runs such a fleet;
    most likely they do not report the floor and PH is the default, so it says nothing (Zug, Solothurn,
    Kreuzlingen, Vorarlberg). Operators that tell their vehicles apart are far below."""
    total: dict[str, int] = {}
    steps: dict[str, int] = {}
    for operator, service, codes in trips:
        days = int.from_bytes(services.get(service, b""), "little").bit_count()
        total[operator] = total.get(operator, 0) + days
        if "PH" in codes:
            steps[operator] = steps.get(operator, 0) + days
    return {o for o, n in steps.items() if n and n >= 0.9 * total[o]}


def is_bus(route_type):
    return route_type == 3 or 700 <= route_type < 800


def load_frequencies(zf):
    """trip_id -> [(start, end, headway)]: template trips repeated every headway seconds."""
    freq: dict[str, list] = {}
    for r in open_csv(zf, "frequencies.txt"):
        freq.setdefault(r["trip_id"], []).append(
            (parse_time(r["start_time"]), parse_time(r["end_time"]), int(r["headway_secs"])))
    return freq


def iter_stop_times(zf):
    """Yield (trip_id, [(seq, stop_id, arr, dep, board)]) grouped by trip."""
    seen: set[str] = set()
    current, rows = None, []
    for r in open_csv(zf, "stop_times.txt"):
        tid = r["trip_id"]
        if tid != current:
            if current is not None:
                yield current, rows
            if tid in seen:
                raise SystemExit(f"stop_times.txt is not grouped by trip_id (trip {tid}); sort it first")
            seen.add(tid)
            current, rows = tid, []
        arr = r.get("arrival_time") or r.get("departure_time")
        dep = r.get("departure_time") or arr
        if not arr:
            continue  # untimed stop
        board = 0 if r.get("pickup_type") == "1" else 1
        rows.append((int(r["stop_sequence"]), r["stop_id"], parse_time(arr), parse_time(dep), board))
    if current is not None:
        yield current, rows


# ---------------------------------------------------------------- writing

DDL = """
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT) WITHOUT ROWID;
CREATE TABLE stops(id INTEGER PRIMARY KEY, ref TEXT NOT NULL, name TEXT NOT NULL,
                   norm TEXT NOT NULL, lat REAL NOT NULL, lon REAL NOT NULL);
CREATE TABLE routes(id INTEGER PRIMARY KEY, short_name TEXT, long_name TEXT, category TEXT,
                    type INTEGER, agency TEXT);
CREATE TABLE patterns(id INTEGER PRIMARY KEY, route_id INTEGER NOT NULL, headsign TEXT);
CREATE TABLE pattern_stops(pattern_id INTEGER NOT NULL, seq INTEGER NOT NULL,
                           stop_id INTEGER NOT NULL, arr INTEGER NOT NULL, dep INTEGER NOT NULL,
                           board INTEGER NOT NULL, PRIMARY KEY(pattern_id, seq)) WITHOUT ROWID;
CREATE TABLE trips(pattern_id INTEGER NOT NULL, service_id INTEGER NOT NULL, start INTEGER NOT NULL,
                   features INTEGER);
CREATE TABLE services(id INTEGER PRIMARY KEY, bits BLOB NOT NULL);
CREATE TABLE feature_sets(id INTEGER PRIMARY KEY, codes TEXT NOT NULL);
CREATE TABLE occupancy(pattern_id INTEGER NOT NULL, start INTEGER NOT NULL, day INTEGER NOT NULL,
                       levels TEXT NOT NULL, PRIMARY KEY(pattern_id, day, start)) WITHOUT ROWID;
"""

INDEXES = """
CREATE INDEX pattern_stops_stop ON pattern_stops(stop_id);
CREATE INDEX trips_pattern_start ON trips(pattern_id, start);
CREATE INDEX stops_norm ON stops(norm);
CREATE INDEX stops_ref ON stops(ref);
CREATE INDEX stops_lat ON stops(lat);
"""


def gzip_file(src: str):
    dst = src + ".gz"
    with open(src, "rb") as fi, gzip.open(dst, "wb", compresslevel=9) as fo:
        shutil.copyfileobj(fi, fo, 1 << 20)
    h = hashlib.sha256()
    with open(dst, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    raw_size = os.path.getsize(src)
    os.remove(src)
    return dst, os.path.getsize(dst), raw_size, h.hexdigest()


# ---------------------------------------------------------------- main

TOLERANCE = 120  # seconds: copies of a trip may differ this much at any stop


def drop_duplicates(trips_out, patterns, route_ids, routes, service_ids):
    """Removes trips that a passenger would see twice: the same line, operator,
    headsign and stops, at most TOLERANCE apart at every stop, on the same day.
    The feed lists some lines twice under two line registrations (e.g.
    PostAuto 217 Muri - Affoltern, which crosses a cantonal border), every day,
    sometimes a minute apart. A copy only removes the days it shares with a
    trip already kept; its other days stay."""
    route_by_pid = {pid: rid for rid, pid in route_ids.items()}
    info = {}  # pid -> (group, route id, departure offsets)
    for k, pid in patterns.items():
        rid = route_by_pid[k[0]]
        info[pid] = ((routes[rid], k[1], k[2]), rid, k[4])
    bits_by_sid = {sid: int.from_bytes(b, "little") for b, sid in service_ids.items()}
    nbytes = len(next(iter(service_ids))) if service_ids else 0
    # group -> minute -> trips kept: [pid, start, bits]
    kept_by: dict[tuple, dict[int, list]] = {}
    kept = []
    for pid, sid, start, *rest in sorted(trips_out, key=lambda t: t[2]):
        group, rid, deps = info[pid]
        bits = bits_by_sid[sid]
        buckets = kept_by.setdefault(group, {})
        seen = 0
        for m in range(start // 60 - TOLERANCE // 60 - 1, start // 60 + TOLERANCE // 60 + 2):
            for other in buckets.get(m, ()):
                opid, ostart, obits = other
                if not obits & bits:
                    continue
                if opid == pid and ostart == start:
                    seen |= obits  # the same trip again
                    continue
                orid, odeps = info[opid][1], info[opid][2]
                if orid != rid and all(abs(start + d - ostart - od) <= TOLERANCE for d, od in zip(deps, odeps)):
                    seen |= obits
        new = bits & ~seen
        if not new:
            continue
        if new != bits:
            b = new.to_bytes(nbytes, "little")
            sid = service_ids.get(b) or service_ids.setdefault(b, len(service_ids) + 1)
            bits_by_sid[sid] = new
        buckets.setdefault(start // 60, []).append((pid, start, new))
        kept.append((pid, sid, start, *rest))
    used = {t[0] for t in kept}
    log(f"duplicates: {len(trips_out) - len(kept)} trips dropped, "
        f"{len(patterns) - len(used)} patterns no longer used")
    return kept, {k: pid for k, pid in patterns.items() if pid in used}


def station_uic(station_id: str, uic: dict) -> str | None:
    """UIC number of a station, as the occupancy forecast names it (8503000 for ch:1:sloid:3000)."""
    if station_id in uic:
        return uic[station_id]
    m = SLOID_RE.match(stop_ref(station_id))
    return f"85{int(m.group(1).rsplit(':', 1)[1]):05d}" if m else None


def match_occupancy(path, trips_out, patterns, uic_by_stop, service_ids, feed_start, n_days, first, days):
    """Occupancy rows {(pattern_id, day, start): levels} for the forecast's trains on
    [first, first + days). A train is found by operator and train number among the trips
    running that day, then each section by station and departure minute."""
    by_train: dict[tuple, list] = {}
    for pid, sid, start, _, key in trips_out:
        if key:
            by_train.setdefault(key, []).append((pid, sid, start))
    calls = {pid: (k[2], k[4]) for k, pid in patterns.items()}
    bits = {sid: int.from_bytes(b, "little") for b, sid in service_ids.items()}
    rows: dict[tuple, str] = {}
    trains = found = 0
    with zipfile.ZipFile(path) as zf:
        for name in sorted(zf.namelist()):
            m = re.match(r"(\d{4}-\d\d-\d\d)/[^/]+\.json$", name)
            if not m:
                continue
            date = dt.date.fromisoformat(m.group(1))
            day = (date - feed_start).days
            if not (first <= date < first + dt.timedelta(days=days) and 0 <= day < n_days):
                continue
            with zf.open(name) as f:
                data = json.load(f)
            operator = str(data.get("operatorRef", ""))
            for train in data.get("trains", []):
                trains += 1
                sections = []
                for sec in train.get("sections", []):
                    t = parse_time(sec["departureTime"]) + 86400 * int(sec.get("departureDayShift") or 0)
                    lv = {o.get("fareClass"): OCCUPANCY_LEVELS.get(o.get("occupancyLevel"), 0)
                          for o in sec.get("expectedDepartureOccupancies", [])}
                    sections.append((str(sec.get("departureStationId")), t // 60,
                                     lv.get("firstClass", 0) * 4 + lv.get("secondClass", 0)))
                for pid, sid, start in by_train.get((operator, str(train.get("trainNumber", ""))), ()):
                    if not bits[sid] >> day & 1:
                        continue
                    stations, deps = calls[pid]
                    at = {(uic_by_stop.get(st), (start + d) // 60): i for i, (st, d) in enumerate(zip(stations, deps))}
                    levels = [0] * len(stations)
                    for uic, minute, value in sections:
                        i = at.get((uic, minute))
                        if i is not None:
                            levels[i] = value
                    if any(levels):
                        rows[(pid, day, start)] = "".join(f"{v:x}" for v in levels)
                        found += 1
                        break
    log(f"occupancy: {found} of {trains} forecast trains matched, {len(rows)} rows")
    return rows


def build(gtfs_path: str, out_dir: str, base_url: str, occupancy_path: str | None = None,
          occupancy_days: int = 14, today: dt.date | None = None, created: str | None = None):
    os.makedirs(out_dir, exist_ok=True)
    created = created or dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

    stop_ids: dict[str, int] = {}
    route_ids: dict[str, int] = {}
    service_ids: dict[bytes, int] = {}
    patterns: dict[tuple, int] = {}
    feature_ids: dict[tuple, int] = {}
    # (pattern, service, start, feature set or None, (agency, train number) or None)
    trips_out: list[tuple] = []

    def intern(d, key):
        v = d.get(key)
        if v is None:
            v = d[key] = len(d) + 1
        return v

    with zipfile.ZipFile(gtfs_path) as zf:
        log("reading stops, calendars, routes, trips")
        stops, station, uic = load_stops(zf)
        feed_start, n_days, services = load_services(zf)
        routes = load_routes(zf)
        route_agency = load_route_agencies(zf)
        trips = load_trips(zf)
        floors = agree_on_floor({k: ((route_agency.get(t[0]), routes[t[0]][0], t[2]), t[1], t[3], t[5], t[4])
                                 for k, t in trips.items() if t[0] in routes and ("NF" in t[4] or "PH" in t[4])},
                                services)
        for k, codes in floors.items():
            trips[k] = (*trips[k][:4], codes, trips[k][5])
        log(f"{len(floors)} trips low-floor as in their planned copy")
        buses = {k: route_agency.get(k, "") for k, r in routes.items() if is_bus(r[3])}
        silent = floor_not_reported(((buses[t[0]], t[1], t[4]) for t in trips.values() if t[0] in buses), services)
        for k, t in trips.items():
            if "PH" in t[4] and buses.get(t[0]) in silent:
                trips[k] = (*t[:4], tuple(c for c in t[4] if c != "PH"), t[5])
        log(f"floor not reported by {len(silent)} bus operators: {' '.join(sorted(silent))}")
        freqs = load_frequencies(zf)
        log(f"{len(stops)} stops, {len(routes)} routes, {len(trips)} trips, {n_days} days")
        # Plain dict: bitset -> has any day. Services that never run are dropped.
        active = {k: any(v) for k, v in services.items()}

        n = 0
        for trip_id, rows in iter_stop_times(zf):
            n += 1
            if n % 250_000 == 0:
                log(f"  {n} trips, {len(patterns)} patterns")
            t = trips.get(trip_id)
            if t is None or len(rows) < 2:
                continue
            route_id, service_id, headsign, number, codes, _ = t
            if not active.get(service_id) or route_id not in routes:
                continue
            rows.sort()
            stations = [station.get(r[1]) for r in rows]
            if None in stations:
                continue
            start = rows[0][3]
            if not headsign:
                headsign = stops[stations[-1]][0]
            key = (
                intern(route_ids, route_id),
                headsign,
                tuple(intern(stop_ids, s) for s in stations),
                tuple(r[2] - start for r in rows),
                tuple(r[3] - start for r in rows),
                tuple(r[4] for r in rows),
            )
            pid = intern(patterns, key)
            sid = intern(service_ids, services[service_id])
            feats = intern(feature_ids, codes) if codes else None
            if trip_id in freqs:
                for f_start, f_end, headway in freqs[trip_id]:
                    for s in range(f_start, f_end, max(headway, 60)):
                        trips_out.append((pid, sid, s, feats, None))
            else:
                train = (route_agency.get(route_id, ""), number) if number else None
                trips_out.append((pid, sid, start, feats, train))
        log(f"{n} trips read: {len(trips_out)} kept, {len(patterns)} patterns, "
            f"{len(service_ids)} distinct calendars, {len(stop_ids)} stations")
        trips_out, patterns = drop_duplicates(trips_out, patterns, route_ids, routes, service_ids)

    occupancy = {}
    if occupancy_path:
        uic_by_stop = {pid: station_uic(sid, uic) for sid, pid in stop_ids.items()}
        occupancy = match_occupancy(occupancy_path, trips_out, patterns, uic_by_stop, service_ids, feed_start,
                                    n_days, today or dt.date.today(), occupancy_days)
    extras = "features occupancy" if occupancy_path else "features"

    feed_end = feed_start + dt.timedelta(days=n_days - 1)
    path = os.path.join(out_dir, f"{PACK_ID}.sqlite")
    if os.path.exists(path):
        os.remove(path)
    db = sqlite3.connect(path)
    db.executescript(DDL)
    db.executemany("INSERT INTO meta VALUES(?,?)", [
        ("schema", str(SCHEMA_VERSION)), ("name", PACK_NAME),
        ("feed_start", feed_start.strftime("%Y%m%d")), ("feed_end", feed_end.strftime("%Y%m%d")),
        ("created", created), ("extras", extras),
    ])
    db.executemany("INSERT INTO stops VALUES(?,?,?,?,?,?)", (
        (pid, stop_ref(sid), stops[sid][0], normalize(stops[sid][0]),
         round(stops[sid][1], 6), round(stops[sid][2], 6))
        for sid, pid in stop_ids.items()))
    db.executemany("INSERT INTO routes VALUES(?,?,?,?,?,?)", (
        (pid, *routes[rid]) for rid, pid in route_ids.items()))
    db.executemany("INSERT INTO services VALUES(?,?)", ((pid, b) for b, pid in service_ids.items()))
    db.executemany("INSERT INTO patterns VALUES(?,?,?)", (
        (pid, k[0], k[1]) for k, pid in patterns.items()))
    db.executemany("INSERT INTO pattern_stops VALUES(?,?,?,?,?,?)", (
        (pid, i, s, a, d, b)
        for k, pid in patterns.items()
        for i, (s, a, d, b) in enumerate(zip(k[2], k[3], k[4], k[5]))))
    db.executemany("INSERT INTO trips VALUES(?,?,?,?)", (t[:4] for t in trips_out))
    db.executemany("INSERT INTO feature_sets VALUES(?,?)", ((fid, " ".join(k)) for k, fid in feature_ids.items()))
    db.executemany("INSERT INTO occupancy VALUES(?,?,?,?)", (
        (pid, start, day, levels) for (pid, day, start), levels in occupancy.items()))
    db.executescript(INDEXES)
    db.commit()
    db.execute("VACUUM")
    db.close()

    log("compressing")
    gz, size, raw_size, sha = gzip_file(path)
    manifest = {
        "schema": SCHEMA_VERSION,
        "created": created,
        "packs": [{
            "id": PACK_ID,
            "name": PACK_NAME,
            "feed_start": feed_start.strftime("%Y%m%d"),
            "feed_end": feed_end.strftime("%Y%m%d"),
            "url": base_url + os.path.basename(gz),
            "size": size,
            "raw_size": raw_size,
            "sha256": sha,
            "stops": len(stop_ids),
            "trips": len(trips_out),
        }],
    }
    with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    log(f"done: {gz} {size / 1e6:.1f} MB (unpacked {raw_size / 1e6:.1f} MB)")
    return manifest


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("gtfs", help="path to the GTFS zip")
    ap.add_argument("--out", default="dist")
    ap.add_argument("--base-url", default="",
                    help="URL prefix where the pack will be hosted (manifest url = base-url + file name)")
    ap.add_argument("--occupancy", help="path to the occupancy forecast JSON archive (occupancyforecastjson.zip)")
    ap.add_argument("--occupancy-days", type=int, default=14, help="days of occupancy forecast to include")
    args = ap.parse_args(argv)
    build(args.gtfs, args.out, args.base_url, args.occupancy, args.occupancy_days)


if __name__ == "__main__":
    main()
