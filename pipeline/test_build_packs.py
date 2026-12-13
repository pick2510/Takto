"""Run: python3 -m unittest pipeline/test_build_packs.py"""
import datetime as dt
import gzip
import json
import os
import shutil
import sqlite3
import sys
import tempfile
import unittest
import zipfile
import zlib
from pathlib import Path

sys.path.insert(0, os.path.dirname(__file__))
import build_packs
import make_web_db  # noqa: E402

FILES = {
    "agency.txt": "agency_id,agency_name\nVBZ,Verkehrsbetriebe Zürich\n",
    "routes.txt": "route_id,agency_id,route_short_name,route_long_name,route_desc,route_type\n"
                  "R4,VBZ,4,,T,900\nR32,VBZ,32,,B,700\nR9,VBZ,9,,T,900\n"
                  # line 4 registered a second time, as in the real feed (PostAuto 217)
                  "R4dup,VBZ,4,,T,900\n",
    "stops.txt": "stop_id,stop_name,stop_lat,stop_lon,location_type,parent_station\n"
                 "Parentch:1:sloid:91000,Zürich Bahnhofplatz/HB,47.3770,8.5400,1,\n"
                 "ch:1:sloid:91000:0:A,Zürich Bahnhofplatz/HB,47.3771,8.5401,,Parentch:1:sloid:91000\n"
                 "ch:1:sloid:91000:0:B,Zürich Bahnhofplatz/HB,47.3772,8.5402,,Parentch:1:sloid:91000\n"
                 "Parentch:1:sloid:91001,Zürich Central,47.3770,8.5440,1,\n"
                 "ch:1:sloid:91001,Zürich Central,47.3770,8.5440,,Parentch:1:sloid:91001\n"
                 "ch:1:sloid:91002,Zürich Tiefenbrunnen,47.3500,8.5600,,\n"
                 "Parent8001093,Hamburg-Altona,53.5526,9.9348,1,\n"
                 "8001093,Hamburg-Altona,53.5526,9.9348,,Parent8001093\n",
    "calendar.txt": "service_id,monday,tuesday,wednesday,thursday,friday,saturday,sunday,start_date,end_date\n"
                    "WD,1,1,1,1,1,0,0,20261207,20261220\n"
                    "WE,0,0,0,0,0,1,1,20261207,20261220\n"
                    "DUP,0,1,0,0,0,1,0,20261207,20261220\n",
    # holiday on Mon 14 Dec: weekday service removed, weekend service added
    "calendar_dates.txt": "service_id,date,exception_type\nWD,20261214,2\nWE,20261214,1\n",
    "trips.txt": "route_id,service_id,trip_id,trip_headsign\n"
                 "R4,WD,t1,Tiefenbrunnen\nR4,WD,t2,Tiefenbrunnen\nR4,WE,t3,Tiefenbrunnen\n"
                 "R32,WD,t4,\nR4,WD,tlate,Tiefenbrunnen\nR9,WD,tfreq,Central\n"
                 # t2 again, leaving a minute earlier, on Tuesdays (a duplicate) and Saturdays (extra days)
                 "R4dup,DUP,t2dup,Tiefenbrunnen\n",
    "frequencies.txt": "trip_id,start_time,end_time,headway_secs\ntfreq,06:00:00,07:00:00,1200\n",
    "stop_times.txt": "trip_id,arrival_time,departure_time,stop_id,stop_sequence,pickup_type\n"
                      "t1,08:00:00,08:00:00,ch:1:sloid:91000:0:A,1,0\nt1,08:02:00,08:02:00,ch:1:sloid:91001,2,0\nt1,08:10:00,08:10:00,ch:1:sloid:91002,3,0\n"
                      "t2,08:15:00,08:15:00,ch:1:sloid:91000:0:B,1,0\nt2,08:17:00,08:17:00,ch:1:sloid:91001,2,0\nt2,08:25:00,08:25:00,ch:1:sloid:91002,3,0\n"
                      "t2dup,08:14:00,08:14:00,ch:1:sloid:91000:0:B,1,0\nt2dup,08:17:00,08:17:00,ch:1:sloid:91001,2,0\nt2dup,08:25:00,08:25:00,ch:1:sloid:91002,3,0\n"
                      "t3,09:00:00,09:00:00,ch:1:sloid:91000:0:A,1,0\nt3,09:02:00,09:02:00,ch:1:sloid:91001,2,0\nt3,09:10:00,09:10:00,ch:1:sloid:91002,3,0\n"
                      "t4,10:00:00,10:00:00,8001093,1,0\nt4,10:30:00,10:30:00,ch:1:sloid:91002,2,0\n"
                      "tlate,24:30:00,24:30:00,ch:1:sloid:91000:0:A,1,0\ntlate,24:32:00,24:32:00,ch:1:sloid:91001,2,0\ntlate,24:40:00,24:40:00,ch:1:sloid:91002,3,0\n"
                      "tfreq,00:00:00,00:00:00,ch:1:sloid:91002,1,1\ntfreq,00:03:00,00:03:00,ch:1:sloid:91000:0:A,2,0\ntfreq,00:05:00,00:05:00,ch:1:sloid:91001,3,0\n",
}

# The query the app runs (app/lib/data/offline/timetable_db.dart): departures at a
# station whose absolute time (trip start + offset) falls inside [lo, hi] seconds.
DEPARTURES_SQL = """
SELECT t.start + ps.dep AS dep, r.short_name, p.headsign, t.service_id
FROM stops s
JOIN pattern_stops ps ON ps.stop_id = s.id
JOIN patterns p ON p.id = ps.pattern_id
JOIN routes r ON r.id = p.route_id
JOIN trips t ON t.pattern_id = ps.pattern_id
WHERE s.ref = ? AND ps.board = 1
  AND t.start BETWEEN ? - ps.dep AND ? - ps.dep
  AND ps.seq < (SELECT MAX(seq) FROM pattern_stops x WHERE x.pattern_id = ps.pattern_id)
ORDER BY dep
"""

HB, CENTRAL, TIEFENBRUNNEN, HAMBURG = "ch:1:sloid:91000", "ch:1:sloid:91001", "ch:1:sloid:91002", "8001093"


def runs(bits: bytes, feed_start: str, day: dt.date) -> bool:
    i = (day - build_packs.parse_date(feed_start)).days
    return 0 <= i < len(bits) * 8 and bool(bits[i >> 3] & (1 << (i & 7)))


class BuildPacksTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp()
        gtfs = os.path.join(cls.tmp, "gtfs.zip")
        with zipfile.ZipFile(gtfs, "w") as zf:
            for name, content in FILES.items():
                zf.writestr(name, content)
        cls.out = os.path.join(cls.tmp, "dist")
        build_packs.build(gtfs, cls.out, "https://example.org/packs/")
        path = os.path.join(cls.tmp, "switzerland.sqlite")
        with gzip.open(os.path.join(cls.out, "switzerland.sqlite.gz")) as fi, open(path, "wb") as fo:
            fo.write(fi.read())
        cls.db = sqlite3.connect(path)

    @classmethod
    def tearDownClass(cls):
        cls.db.close()
        shutil.rmtree(cls.tmp)

    def departures(self, ref, day, lo, hi):
        db = self.db
        feed_start = db.execute("SELECT value FROM meta WHERE key='feed_start'").fetchone()[0]
        services = dict(db.execute("SELECT id, bits FROM services"))
        rows = db.execute(DEPARTURES_SQL, (ref, lo, hi)).fetchall()
        return [(r[0], r[1], r[2]) for r in rows if runs(services[r[3]], feed_start, day)]

    def test_web_copy_answers_the_same(self):
        web_dir = Path(self.tmp) / "web"
        info = make_web_db.build(Path(self.out) / "switzerland.sqlite.gz", web_dir)
        config = json.loads((web_dir / "config.json").read_text())
        self.assertEqual(config["databaseLengthBytes"], info["bytes"])
        self.assertEqual(config["requestChunkSize"], 1024)
        joined = Path(self.tmp) / "web.sqlite"
        joined.write_bytes(b"".join(p.read_bytes() for p in sorted(web_dir.glob(make_web_db.PREFIX + "*"))))
        web = sqlite3.connect(joined)
        self.assertEqual(web.execute("PRAGMA page_size").fetchone()[0], 1024)
        self.assertEqual(web.execute("SELECT value FROM meta WHERE key = 'layout'").fetchone()[0], "web")
        # Every departure of the phone query, and nothing else, is in the stop's block.
        for ref in (HB, CENTRAL, TIEFENBRUNNEN):
            (sid,) = web.execute("SELECT id FROM stops WHERE ref = ?", (ref,)).fetchone()
            row = web.execute("SELECT data FROM stop_departures WHERE id = ?", (sid,)).fetchone()
            got = []
            for _pid, dep, line, _cat, _typ, head, deltas, svcs, _agency in (json.loads(zlib.decompress(row[0])) if row else []):
                start = 0
                for d, svc in zip(deltas, svcs):
                    start += d
                    got.append((start + dep, line, head, svc))
            want = self.db.execute(DEPARTURES_SQL, (ref, -10**6, 10**6)).fetchall()
            self.assertEqual(sorted(got), sorted(want), ref)
        words = {w for (w,) in web.execute("SELECT word FROM stop_words")}
        self.assertTrue({"zurich", "hb", "tiefenbrunnen"} <= words, words)
        web.close()

    def test_manifest(self):
        with open(os.path.join(self.out, "manifest.json")) as f:
            m = json.load(f)
        pack = m["packs"][0]
        self.assertEqual((pack["feed_start"], pack["feed_end"]), ("20261207", "20261220"))
        self.assertEqual(pack["url"], "https://example.org/packs/switzerland.sqlite.gz")
        self.assertEqual(pack["stops"], 4)  # platforms collapsed into their stations

    def test_stop_refs_match_ojp(self):
        refs = dict(self.db.execute("SELECT ref, norm FROM stops"))
        self.assertEqual(refs, {
            HB: "zurich bahnhofplatz hb", CENTRAL: "zurich central",
            TIEFENBRUNNEN: "zurich tiefenbrunnen", HAMBURG: "hamburg altona",
        })

    def test_patterns_are_shared(self):
        n = self.db.execute("SELECT COUNT(*) FROM patterns p JOIN routes r ON r.id=p.route_id "
                            "WHERE r.id = (SELECT MIN(id) FROM routes WHERE short_name='4')").fetchone()[0]
        self.assertEqual(n, 1)  # t1, t2, t3, tlate: same stops and relative times
        self.assertEqual(self.db.execute("SELECT category FROM routes WHERE short_name='4'").fetchone(), ("T",))

    def test_weekday_departures(self):
        tue = dt.date(2026, 12, 8)
        self.assertEqual(self.departures(CENTRAL, tue, 7 * 3600, 9 * 3600), [
            (8 * 3600 + 120, "4", "Tiefenbrunnen"), (8 * 3600 + 17 * 60, "4", "Tiefenbrunnen")])

    def test_duplicate_line_shows_once(self):
        tue = dt.date(2026, 12, 8)
        self.assertEqual(len(self.departures(HB, tue, 8 * 3600, 8 * 3600 + 20 * 60)), 2)
        sat = dt.date(2026, 12, 12)
        self.assertEqual([d[0] for d in self.departures(CENTRAL, sat, 7 * 3600, 10 * 3600)],
                         [8 * 3600 + 17 * 60, 9 * 3600 + 120])

    def test_holiday_uses_weekend_service(self):
        hol = dt.date(2026, 12, 14)
        self.assertEqual([d[0] for d in self.departures(CENTRAL, hol, 7 * 3600, 10 * 3600)], [9 * 3600 + 120])

    def test_last_stop_and_no_boarding_are_not_departures(self):
        tue = dt.date(2026, 12, 8)
        self.assertEqual(self.departures(TIEFENBRUNNEN, tue, 0, 30 * 3600), [])

    def test_missing_headsign_uses_last_stop(self):
        tue = dt.date(2026, 12, 8)
        self.assertEqual(self.departures(HAMBURG, tue, 0, 30 * 3600)[0][2], "Zürich Tiefenbrunnen")

    def test_after_midnight(self):
        tue = dt.date(2026, 12, 8)
        self.assertEqual(self.departures(CENTRAL, tue, 24 * 3600, 25 * 3600)[0][0], 24 * 3600 + 32 * 60)

    def test_frequencies_expand(self):
        tue = dt.date(2026, 12, 8)
        line9 = [d[0] for d in self.departures(HB, tue, 6 * 3600, 7 * 3600) if d[1] == "9"]
        self.assertEqual(line9, [6 * 3600 + 180, 6 * 3600 + 1380, 6 * 3600 + 2580])


if __name__ == "__main__":
    unittest.main()
