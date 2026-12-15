"""Builds app/test/fixtures/mini.sqlite (phone pack) and mini_web.sqlite (web copy,
see make_web_db.py) from the synthetic feed in test_build_packs.py.

Run: python3 pipeline/make_test_fixture.py
"""
import gzip
import os
import shutil
import sys
import tempfile
import zipfile
from pathlib import Path

sys.path.insert(0, os.path.dirname(__file__))
import build_packs  # noqa: E402
import make_web_db  # noqa: E402
from test_build_packs import FILES, OCCUPANCY_TODAY, write_occupancy  # noqa: E402

out = os.path.join(os.path.dirname(__file__), "..", "app", "test", "fixtures", "mini.sqlite")
with tempfile.TemporaryDirectory() as tmp:
    gtfs = os.path.join(tmp, "gtfs.zip")
    with zipfile.ZipFile(gtfs, "w") as zf:
        for name, content in FILES.items():
            zf.writestr(name, content)
    occupancy = os.path.join(tmp, "occupancy.zip")
    write_occupancy(occupancy)
    # A fixed build time: test/pack_update_test.dart compares it with a release's.
    build_packs.build(gtfs, tmp, "", occupancy, 14, OCCUPANCY_TODAY, created="2026-12-13T11:57:03Z")
    with gzip.open(os.path.join(tmp, "switzerland.sqlite.gz")) as fi, open(out, "wb") as fo:
        shutil.copyfileobj(fi, fo)
    web_dir = os.path.join(tmp, "web")
    make_web_db.build(Path(tmp) / "switzerland.sqlite.gz", Path(web_dir))
    web_out = out.replace("mini.sqlite", "mini_web.sqlite")
    with open(web_out, "wb") as fo:
        for chunk in sorted(Path(web_dir).glob(make_web_db.PREFIX + "*")):
            fo.write(chunk.read_bytes())
print("wrote", os.path.normpath(out), "and mini_web.sqlite")
