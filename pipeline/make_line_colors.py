"""Official line colours for the app: app/assets/line_colors.json.

Source: Traewelling/line-colors, line-colors-CH.csv (CC0-1.0), collected from
the operators' network maps (e.g. ZVV Netzplan Stadt Zürich 2026) and keyed by
the GTFS agency id of the opentransportdata.swiss feed, which is also the
operator id in OJP ("ojp:849").

Output:
  {"source": ..., "lines": {"849": {"2": ["e30613", "ffffff", null], ...}},
   "names": {"Verkehrsbetriebe Zürich": "849", ...}}
"names" maps GTFS agency names (the offline timetable stores the name) to ids.

Run: python3 pipeline/make_line_colors.py [csv] [out]
"""
import csv
import io
import json
import sys
import urllib.request
from pathlib import Path

SOURCE = "https://raw.githubusercontent.com/Traewelling/line-colors/main/line-colors-CH.csv"
SUFFIX = " INFO+"  # a second agency entry of the same operator, e.g. "Verkehrsbetriebe Zürich INFO+"


def hex6(c: str):
    c = (c or "").strip().lstrip("#").lower()
    return c if len(c) == 6 else None


def build(text: str) -> dict:
    rows = list(csv.DictReader(io.StringIO(text)))
    names: dict[str, str] = {}
    for r in rows:
        name, aid = r["GTFSAgencyName"].strip(), r["GTFSAgencyID"].strip()
        if aid and name and not name.endswith(SUFFIX):
            names.setdefault(name, aid)
    lines: dict[str, dict[str, list]] = {}
    for r in rows:
        aid, name, line = r["GTFSAgencyID"].strip(), r["GTFSAgencyName"].strip(), r["lineName"].strip()
        bg, fg = hex6(r["backgroundColor"]), hex6(r["textColor"])
        if not (aid and line and bg and fg):
            continue
        entry = [bg, fg, hex6(r["borderColor"])]
        lines.setdefault(aid, {})[line] = entry
        # "X INFO+" is the same operator as "X": its lines count there too,
        # unless "X" has its own entry for the line.
        if name.endswith(SUFFIX) and (main := names.get(name[: -len(SUFFIX)])):
            lines.setdefault(main, {}).setdefault(line, entry)
    return {"source": SOURCE + " (CC0-1.0)", "lines": lines, "names": names}


def main(argv=None):
    argv = argv if argv is not None else sys.argv[1:]
    text = Path(argv[0]).read_text() if argv else urllib.request.urlopen(SOURCE, timeout=30).read().decode()
    out = Path(argv[1] if len(argv) > 1 else Path(__file__).parent.parent / "app/assets/line_colors.json")
    data = build(text)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":"), sort_keys=True))
    print(f"{sum(len(v) for v in data['lines'].values())} lines of {len(data['lines'])} operators -> {out}")


if __name__ == "__main__":
    main()
