"""Official line colours for the app: app/assets/line_colors.json.

Sources:
- Traewelling/line-colors, line-colors-CH.csv (CC0-1.0), collected from the
  operators' network maps (e.g. ZVV Netzplan Stadt Zürich 2026);
- pipeline/line_colors_zvv.csv, read from the ZVV network maps (Zürich
  S-Bahn, Stadtbus Winterthur).
Both are keyed by the GTFS agency id of the opentransportdata.swiss feed,
which is also the operator id in OJP ("ojp:849").

The same operator runs S-Bahn lines of the same name in several networks
(SBB S3 in Zürich, Basel, Bern …), so S-Bahn colours carry a region: the app
uses the one whose box contains the stop.

Output:
  {"source": [...], "regions": {"zvv": [lat0, lon0, lat1, lon1], ...},
   "operators": {"801": ["ffcc00", "000000", null]},  # every line of the operator
   "lines": {"849": {"2": [["e30613", "ffffff", null, null]], ...}},
   "names": {"Verkehrsbetriebe Zürich": "849", ...}}
"names" maps GTFS agency names (the offline timetable stores the name) to ids.

Run: python3 pipeline/make_line_colors.py [community.csv] [out]
"""
import csv
import io
import json
import sys
import urllib.request
from pathlib import Path

SOURCE = "https://raw.githubusercontent.com/Traewelling/line-colors/main/line-colors-CH.csv"
ZVV = Path(__file__).parent / "line_colors_zvv.csv"
SUFFIX = " INFO+"  # a second agency entry of the same operator, e.g. "Verkehrsbetriebe Zürich INFO+"

# Rough boxes of the S-Bahn networks (lat0, lon0, lat1, lon1). Where boxes
# overlap (Zug), the region whose centre is nearest the stop wins.
REGIONS = {
    "zvv": [47.19, 8.35, 47.75, 9.05],
    "s-bahn-basel": [47.30, 7.30, 47.75, 8.15],
    "s-bahn-bern": [46.65, 6.90, 47.28, 7.95],
    "s-bahn-zentralschweiz": [46.75, 7.85, 47.30, 8.85],
}


# Operators whose every line has one colour, whatever the line lists say:
# PostAuto / CarPostal / AutoPostale is always yellow with black text.
# GTFS agency id -> (name, background, text, border).
OPERATORS = {
    "801": ("PostAuto AG", "ffcc00", "000000", None),
    "765": ("PostAuto AG (Bus Commune Sion)", "ffcc00", "000000", None),
    "7088": ("Trägerverein Historische Postautolinie", "ffcc00", "000000", None),
}


def region_of(row) -> str | None:
    if row.get("region"):
        return row["region"]
    # Only the S-Bahn networks of the community list are regional.
    op = row["shortOperatorName"]
    return next((r for r in REGIONS if r.startswith("s-bahn-") and op.startswith(r)), None)


def hex6(c: str):
    c = (c or "").strip().lstrip("#").lower()
    return c if len(c) == 6 else None


def build(text: str, extra: str = "") -> dict:
    rows = list(csv.DictReader(io.StringIO(text)))
    rows += list(csv.DictReader(io.StringIO("\n".join(l for l in extra.splitlines() if not l.startswith("#")))))
    names: dict[str, str] = {}
    for r in rows:
        name, aid = r["GTFSAgencyName"].strip(), r["GTFSAgencyID"].strip()
        if aid and name and not name.endswith(SUFFIX):
            names.setdefault(name, aid)
    lines: dict[str, dict[str, list]] = {}

    def add(aid, line, entry):
        found = lines.setdefault(aid, {}).setdefault(line, [])
        if not any(e[3] == entry[3] for e in found):  # first source wins per region
            found.append(entry)

    for r in rows:
        aid, name, line = r["GTFSAgencyID"].strip(), r["GTFSAgencyName"].strip(), r["lineName"].strip()
        bg, fg = hex6(r["backgroundColor"]), hex6(r["textColor"])
        if not (aid and line and bg and fg):
            continue
        entry = [bg, fg, hex6(r["borderColor"]), region_of(r)]
        add(aid, line, entry)
        # "X INFO+" is the same operator as "X": its lines count there too.
        if name.endswith(SUFFIX) and (main := names.get(name[: -len(SUFFIX)])):
            add(main, line, entry)
    operators = {}
    for aid, (name, bg, fg, border) in OPERATORS.items():
        names.setdefault(name, aid)
        operators[aid] = [bg, fg, border]
        lines.pop(aid, None)  # the operator colour wins
    return {"source": [SOURCE + " (CC0-1.0)", "ZVV network maps (pipeline/line_colors_zvv.csv)"],
            "regions": REGIONS, "operators": operators, "lines": lines, "names": names}


def main(argv=None):
    argv = argv if argv is not None else sys.argv[1:]
    text = Path(argv[0]).read_text() if argv else urllib.request.urlopen(SOURCE, timeout=30).read().decode()
    out = Path(argv[1] if len(argv) > 1 else Path(__file__).parent.parent / "app/assets/line_colors.json")
    data = build(text, ZVV.read_text())
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":"), sort_keys=True))
    n = sum(len(e) for v in data["lines"].values() for e in v.values())
    print(f"{n} line colours of {len(data['lines'])} operators -> {out}")


if __name__ == "__main__":
    main()
