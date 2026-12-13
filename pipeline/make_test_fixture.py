"""Builds app/test/fixtures/mini.sqlite from the synthetic feed in test_build_packs.py.

Run: python3 pipeline/make_test_fixture.py
"""
import gzip
import os
import shutil
import sys
import tempfile
import zipfile

sys.path.insert(0, os.path.dirname(__file__))
import build_packs  # noqa: E402
from test_build_packs import FILES  # noqa: E402

out = os.path.join(os.path.dirname(__file__), "..", "app", "test", "fixtures", "mini.sqlite")
with tempfile.TemporaryDirectory() as tmp:
    gtfs = os.path.join(tmp, "gtfs.zip")
    with zipfile.ZipFile(gtfs, "w") as zf:
        for name, content in FILES.items():
            zf.writestr(name, content)
    build_packs.build(gtfs, tmp, "")
    with gzip.open(os.path.join(tmp, "switzerland.sqlite.gz")) as fi, open(out, "wb") as fo:
        shutil.copyfileobj(fi, fo)
print("wrote", os.path.normpath(out))
