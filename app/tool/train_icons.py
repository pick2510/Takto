"""Train feature and occupancy icons: designed here as SVG path data on a 24-unit grid, written out
as Flutter drawing code (lib/ui/train_glyphs.dart), so the app needs no SVG package.

    python3 tool/train_icons.py            # writes lib/ui/train_glyphs.dart
    python3 tool/train_icons.py --sheet F  # also writes a preview page F (HTML) to look at

Each icon is a list of (operation, shape): "stroke" draws a 1.8 line in the text colour, "fill"
fills, "clear" cuts out (to keep a badge apart from what it overlaps). Shapes are SVG path data,
("circle", cx, cy, r) or ("rect", x, y, w, h, rx). A "group" moves and scales its shapes.
"""
import re
import sys

W = 1.8

BIKE = [
    ("stroke", ("circle", 6, 16.5, 3.6)),
    ("stroke", ("circle", 18, 16.5, 3.6)),
    ("stroke", "M6 16.5h5.5L9.5 9.8 6 16.5M9.5 9.8H16l-4.5 6.7M16 9.8l2 6.7M16 9.8l-.8-2.5h2.5M8 9.8h3"),
]


def group(dx, dy, k, ops):
    return [("group", (dx, dy, k), ops)]


def person(x, on):
    o = 1 if on else 0.28
    return [("fill", ("circle", x, 6.2, 2.3), o), ("fill", f"M{x - 3.1} 20.5v-6.8a3.1 3.1 0 0 1 6.2 0v6.8z", o)]


def occupancy(n):
    return [op for i, x in enumerate((5, 12, 19)) for op in person(x, i < n)]


ICONS = {
    "restaurant": [("stroke", "M6.5 3v5a2 2 0 0 0 4 0V3M8.5 3v18M16.5 21V3c2.3 1.6 3.2 4.6 3.2 7.6h-3.2")],
    "bistro": [
        ("stroke", "M4.5 9.5h11v4.5a5 5 0 0 1-5 5h-1a5 5 0 0 1-5-5zM15.5 11h1.3a2.6 2.6 0 0 1 0 5.2h-1.6"),
        ("stroke", "M8 3.5c-.9 1 .9 2 0 3M12 3.5c-.9 1 .9 2 0 3"),
    ],
    "vending": [
        ("stroke", ("rect", 5, 3, 14, 18, 2)),
        ("stroke", "M8.5 7h4.5M8.5 10.5h4.5M16 7v3.5M8.5 15h7v3h-7z"),
    ],
    "playArea": [
        ("stroke", "M3.5 21V10M7.5 21V10M3.5 13.8h4M3.5 17.5h4M3 10h6.5c4.5 0 5.5 10.5 11.5 10.5"),
        ("fill", ("circle", 5.6, 4.3, 1.8)),
        ("fill", "M3.9 9.6V8a1.7 1.7 0 0 1 3.4 0v1.6z"),
    ],
    "familyZone": [
        ("fill", ("circle", 8, 4.6, 2.3)),
        ("fill", "M4.7 21v-9.3a3.3 3.3 0 0 1 6.6 0V21z"),
        ("fill", ("circle", 17, 10.4, 1.9)),
        ("fill", "M14.4 21v-5.5a2.6 2.6 0 0 1 5.2 0V21z"),
    ],
    "quietZone": [("stroke", "M3.5 9.5h3.3L11.5 5.5v13l-4.7-4H3.5zM15.5 9.5l5 5M20.5 9.5l-5 5")],
    "businessZone": [("stroke", ("rect", 5, 5, 14, 10, 1.3)), ("stroke", "M2.5 18.5h19M5 15l-2.5 3.5M19 15l2.5 3.5")],
    "stepFree": [
        ("stroke", ("circle", 10.5, 4, 1.8)),
        ("stroke", "M10.5 7v6.3h5.6l2.6 5.2 1.8-.8M10.5 10h4.6M7.6 10.2a5.6 5.6 0 1 0 7.3 8.4"),
    ],
    "steps": [("stroke", "M3 20.5h5v-5h5v-5h5V5.5h3")],
    "reservation": [
        ("stroke", "M6.5 4v9.3A1.7 1.7 0 0 0 8.2 15h7.3M6.5 11.5h7.3a1.7 1.7 0 0 1 1.7 1.7V15M8.5 15v5.5M14 15v5.5"),
        ("clear", "M16.5 1.8h5v8l-2.5-2-2.5 2z", 1.4),
        ("fill", "M16.5 1.8h5v8l-2.5-2-2.5 2z"),
    ],
    "secondClassOnly": [
        ("stroke", ("rect", 3.5, 3.5, 17, 17, 3.5)),
        ("stroke", "M9.3 9.6a2.8 2.8 0 1 1 4.9 1.9L9.3 16.5h5.6"),
    ],
    "wifi": [
        ("stroke", "M2.6 9.3a14 14 0 0 1 18.8 0M5.7 12.7a9.4 9.4 0 0 1 12.6 0M8.9 16a4.8 4.8 0 0 1 6.2 0"),
        ("fill", ("circle", 12, 19.2, 1.3)),
    ],
    "bike": BIKE,
    "bikeReservation": group(-1.5, 1.5, 1, BIKE)
    + [("clear", "M16.5 1.8h5v8l-2.5-2-2.5 2z", 1.4), ("fill", "M16.5 1.8h5v8l-2.5-2-2.5 2z")],
    "bikeLimited": group(1.7, -4.2, 0.86, BIKE)
    + [
        ("fill", ("rect", 4, 18.5, 4.4, 3, 1)),
        ("stroke", ("rect", 9.8, 18.5, 4.4, 3, 1), 1.3),
        ("stroke", ("rect", 15.6, 18.5, 4.4, 3, 1), 1.3),
    ],
    "noBike": BIKE + [("clear", "M3.5 3.5l17 17", 4.5), ("stroke", "M3.5 3.5l17 17")],
    "plane": [
        (
            "stroke",
            "M10.2 20.5l1.6-6.2-5.6 1.4-1.7 1.9-1.4-.4.9-2.6-2-2 1.1-.8 2.3 1.2 5.2-1.4L7 4.4 8.6 3.5l6.6 6.8 "
            "4.6-1.3a1.6 1.6 0 0 1 .9 3.1l-4.6 1.3-1.7 7.3z",
        )
    ],
    # Coaches in a train's formation (the coach strip): what a coach is, and what it has room for.
    "wheelchairSpace": [("stroke", ("rect", 2.5, 2.5, 19, 19, 3.5))]
    + group(
        3.6,
        3.4,
        0.72,
        [
            ("stroke", ("circle", 10.5, 4, 1.8)),
            ("stroke", "M10.5 7v6.3h5.6l2.6 5.2 1.8-.8M10.5 10h4.6M7.6 10.2a5.6 5.6 0 1 0 7.3 8.4"),
        ],
    ),
    "stroller": [
        ("stroke", "M3.5 10.5h14a6 6 0 0 1-6 6h-2a6 6 0 0 1-6-6zM3.5 10.5a7 7 0 0 1 7-7v7M17.5 10.5l1.4-4.5h2.2"),
        ("stroke", ("circle", 7.5, 19.3, 1.7)),
        ("stroke", ("circle", 14.5, 19.3, 1.7)),
    ],
    "sleeper": [
        ("stroke", "M2.5 18.5V5.5M2.5 14h19v4.5M21.5 14v-2a3 3 0 0 0-3-3h-8v5"),
        ("fill", ("circle", 6.4, 10.9, 2)),
    ],
    "couchette": [
        ("stroke", "M3.5 3v18M20.5 3v18M3.5 10h17M3.5 17.5h17"),
        ("fill", ("circle", 6.6, 7.7, 1.5)),
        ("fill", ("circle", 6.6, 15.2, 1.5)),
    ],
    "baggage": [
        ("stroke", ("rect", 3.5, 7, 17, 12.5, 2)),
        ("stroke", "M9 7V4.8a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1V7M8 7v12.5M16 7v12.5"),
    ],
    "closed": [
        ("stroke", ("rect", 5, 10.5, 14, 10, 2)),
        ("stroke", "M8 10.5V7.5a4 4 0 0 1 8 0v3"),
        ("fill", ("circle", 12, 15.5, 1.4)),
    ],
    # Side view, cab to the right; the coach strip mirrors it to point out of the train.
    "locomotive": [
        ("stroke", "M2.5 16.5V9a2 2 0 0 1 2-2h11l5.5 5.5v4zM15.5 7v5.5h5.5M2 20.5h20M9.5 7l3.5-2.2-2.5-1.8M8 3h5"),
        ("stroke", ("rect", 5.5, 9.5, 6.5, 3, 1)),
        ("fill", ("circle", 7, 18.4, 1.6)),
        ("fill", ("circle", 16.5, 18.4, 1.6)),
    ],
    "occupancyLow": occupancy(1),
    "occupancyMedium": occupancy(2),
    "occupancyHigh": occupancy(3),
}


def n(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return s if s not in ("-0", "") else "0"


def path_calls(d):
    """SVG path data as Dart Path calls, in absolute coordinates."""
    toks = re.findall(r"[MmLlHhVvCcSsAaZz]|-?(?:\d+\.?\d*|\.\d+)", d)
    i, cmd = 0, None
    x = y = sx = sy = 0.0
    last_c = None
    out = []

    def num():
        nonlocal i
        v = float(toks[i])
        i += 1
        return v

    while i < len(toks):
        if re.fullmatch(r"[A-Za-z]", toks[i]):
            cmd = toks[i]
            i += 1
            if cmd in "Zz":
                out.append("..close()")
                x, y = sx, sy
                last_c = None
                continue
        rel = cmd.islower()
        c = cmd.upper()
        ox, oy = (x, y) if rel else (0.0, 0.0)
        if c == "M":
            x, y = ox + num(), oy + num()
            sx, sy = x, y
            out.append(f"..moveTo({n(x)}, {n(y)})")
            cmd = "l" if rel else "L"  # further pairs are lines
            last_c = None
        elif c == "L":
            x, y = ox + num(), oy + num()
            out.append(f"..lineTo({n(x)}, {n(y)})")
            last_c = None
        elif c == "H":
            x = (x if rel else 0) + num()
            out.append(f"..lineTo({n(x)}, {n(y)})")
            last_c = None
        elif c == "V":
            y = (y if rel else 0) + num()
            out.append(f"..lineTo({n(x)}, {n(y)})")
            last_c = None
        elif c in "CS":
            if c == "C":
                x1, y1 = ox + num(), oy + num()
            else:
                x1, y1 = (2 * x - last_c[0], 2 * y - last_c[1]) if last_c else (x, y)
            x2, y2 = ox + num(), oy + num()
            x, y = ox + num(), oy + num()
            out.append(f"..cubicTo({n(x1)}, {n(y1)}, {n(x2)}, {n(y2)}, {n(x)}, {n(y)})")
            last_c = (x2, y2)
        elif c == "A":
            rx, ry, rot = num(), num(), num()
            large, sweep = toks[i] == "1", toks[i + 1] == "1"
            i += 2
            x, y = ox + num(), oy + num()
            out.append(
                f"..arcToPoint(const Offset({n(x)}, {n(y)}), radius: const Radius.elliptical({n(rx)}, {n(ry)}),"
                f" rotation: {n(rot)}, largeArc: {str(large).lower()}, clockwise: {str(sweep).lower()})"
            )
            last_c = None
        else:
            raise ValueError(f"unsupported path command {cmd} in {d}")
    return "Path()" + "".join(out)


def shape_dart(shape):
    if isinstance(shape, str):
        return path_calls(shape)
    if shape[0] == "circle":
        _, cx, cy, r = shape
        return f"Path()..addOval(Rect.fromCircle(center: const Offset({n(cx)}, {n(cy)}), radius: {n(r)}))"
    _, x, y, w, h, rx = shape
    return (
        f"Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH({n(x)}, {n(y)}, {n(w)}, {n(h)}),"
        f" const Radius.circular({n(rx)})))"
    )


def ops_dart(ops, indent="      "):
    lines = []
    for op in ops:
        kind = op[0]
        if kind == "group":
            dx, dy, k = op[1]
            lines.append(f"{indent}ink.group({n(dx)}, {n(dy)}, {n(k)}, () {{")
            lines += ops_dart(op[2], indent + "  ")
            lines.append(f"{indent}}});")
        elif kind == "stroke":
            w = op[2] if len(op) > 2 else W
            lines.append(f"{indent}ink.stroke({shape_dart(op[1])}, {n(w)});")
        elif kind == "fill":
            o = op[2] if len(op) > 2 else 1
            lines.append(f"{indent}ink.fill({shape_dart(op[1])}, {n(o)});")
        elif kind == "clear":
            lines.append(f"{indent}ink.clear({shape_dart(op[1])}, {n(op[2])});")
    return lines


def dart():
    names = list(ICONS)
    out = [
        "// Generated by tool/train_icons.py, where the icons are designed: edit there, not here.",
        "// ignore_for_file: prefer_const_constructors",
        "import 'dart:ui';",
        "",
        "/// Icons for train features and occupancy, drawn on a 24-unit grid.",
        "enum TrainGlyph { " + ", ".join(names) + " }",
        "",
        "/// Draws on a 24 × 24 canvas.",
        "abstract interface class GlyphInk {",
        "  void stroke(Path path, double width);",
        "  void fill(Path path, double opacity);",
        "  /// Cuts [path], widened by [width], out of what is drawn so far.",
        "  void clear(Path path, double width);",
        "  void group(double dx, double dy, double scale, void Function() draw);",
        "}",
        "",
        "void paintGlyph(TrainGlyph glyph, GlyphInk ink) {",
        "  switch (glyph) {",
    ]
    for name in names:
        out.append(f"    case TrainGlyph.{name}:")
        out += ops_dart(ICONS[name])
    out += ["  }", "}", ""]
    cut = [name for name in names if cuts(ICONS[name])]
    out += [
        "/// The icons with cut-outs ([GlyphInk.clear]): only these need a layer of their own, which",
        "/// is costly to draw in a browser on a phone.",
        "const glyphsWithCutouts = {" + ", ".join(f"TrainGlyph.{name}" for name in cut) + "};",
        "",
    ]
    return "\n".join(out)


def cuts(ops):
    return any(op[0] == "clear" or (op[0] == "group" and cuts(op[2])) for op in ops)


def svg_ops(ops):
    parts = []
    for op in ops:
        if op[0] == "group":
            dx, dy, k = op[1]
            parts.append(f'<g transform="translate({dx} {dy}) scale({k})">{svg_ops(op[2])}</g>')
            continue
        shape = op[1]
        if isinstance(shape, str):
            el = f'<path d="{shape}"'
        elif shape[0] == "circle":
            el = f'<circle cx="{shape[1]}" cy="{shape[2]}" r="{shape[3]}"'
        else:
            el = f'<rect x="{shape[1]}" y="{shape[2]}" width="{shape[3]}" height="{shape[4]}" rx="{shape[5]}"'
        if op[0] == "stroke":
            parts.append(el + f' stroke-width="{op[2] if len(op) > 2 else W}"/>')
        elif op[0] == "fill":
            parts.append(el + f' fill="currentColor" stroke="none" opacity="{op[2] if len(op) > 2 else 1}"/>')
        else:
            parts.append(el + f' fill="none" style="stroke:var(--bg)" stroke-width="{op[2]}"/>')
    return "".join(parts)


def sheet():
    def svg(ops, px):
        return (
            f'<svg width="{px}" height="{px}" viewBox="0 0 24 24" fill="none" stroke="currentColor" '
            f'stroke-linecap="round" stroke-linejoin="round">{svg_ops(ops)}</svg>'
        )

    cells = "".join(
        f'<div class="c"><div class="row">{svg(o, 16)}{svg(o, 24)}{svg(o, 48)}</div><span>{k}</span></div>'
        for k, o in ICONS.items()
    )
    sec = lambda cls: f'<section class="{cls}"><div class="g">{cells}</div></section>'
    return f"""<!doctype html><meta charset="utf-8"><style>
body{{margin:0;font-family:-apple-system,Inter,Arial,sans-serif;width:1180px}} section{{padding:14px 22px}}
.light{{--bg:#fff;background:#fff;color:#1c1c1e}} .dark{{--bg:#1c1c1e;background:#1c1c1e;color:#f2f2f7}}
.g{{display:grid;grid-template-columns:repeat(7,1fr);gap:10px 8px}} .c{{display:flex;flex-direction:column;font-size:11px}}
.row{{display:flex;align-items:end;gap:10px;height:50px}} span{{opacity:.6}}</style>{sec("light")}{sec("dark")}"""


if __name__ == "__main__":
    here = __file__.rsplit("/", 1)[0]
    open(f"{here}/../lib/ui/train_glyphs.dart", "w").write(dart())
    if "--sheet" in sys.argv:
        open(sys.argv[sys.argv.index("--sheet") + 1], "w").write(sheet())
