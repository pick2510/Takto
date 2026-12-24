import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/stop_timetable.dart';
import '../l10n/l10n.dart';
import '../models.dart';
import 'widgets.dart';

/// The timetable [tt] as one A4 page, laid out like the ones posted at stops.
///
/// [lines]: how many lines serve each stop ahead, by stop ref, to pick the ones that matter on a long line.
Future<Uint8List> timetablePdf(
  StopTimetable tt, {
  required DateTime created,
  Map<String, int> lines = const {},
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  // The PDF standard fonts have no "–" and no accents beyond Latin-1; only the glyphs used are embedded.
  final regular = pw.Font.ttf(await assets.load('assets/fonts/Roboto-Regular.ttf'));
  final bold = pw.Font.ttf(await assets.load('assets/fonts/Roboto-Bold.ttf'));
  final d = tt.direction;
  final title = '${d.stop.name}, ${d.line}, ${t.towards(tt.destination)}';
  final doc = pw.Document(
    title: title,
    creator: 'Takto',
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  const format = PdfPageFormat.a4;
  const margin = 40.0;
  final width = format.width - 2 * margin;
  doc.addPage(
    pw.Page(
      pageFormat: format,
      margin: const pw.EdgeInsets.all(margin),
      build: (_) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            // A tram every few minutes or many notes: smaller rather than a second page.
            child: pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.topLeft,
              child: pw.SizedBox(
                width: width,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _header(tt),
                    pw.SizedBox(height: 14),
                    // The outer lines are half outside the table: room for them, or they are cut off.
                    pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 1), child: _table(tt, width - 2)),
                    pw.SizedBox(height: 8),
                    ..._notes(tt),
                    pw.SizedBox(height: 16),
                    ..._route(tt, lines, width),
                  ],
                ),
              ),
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            t.pdfFooter(DateFormat('dd.MM.yyyy').format(created)),
            style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey600),
          ),
        ],
      ),
    ),
  );
  return doc.save();
}

/// "Winterthur, Loki - 7 - Elsau, Melcher.pdf" without what file systems do not take.
String timetableFileName(StopTimetable tt) =>
    '${'${tt.direction.stop.name} - ${tt.direction.line} - ${tt.destinations.join(', ')}'.replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ')}.pdf';

PdfColor _color(int argb) => PdfColor.fromInt(argb);

pw.Widget _header(StopTimetable tt) {
  final d = tt.direction;
  final colors = LineColors.current.of(d.line, d.operator, at: d.stop);
  final (bg, fg) = colors == null
      ? (PdfColors.white, PdfColors.black)
      : (_color(colors.$1.toARGB32()), _color(colors.$2.toARGB32()));
  final border = colors == null ? PdfColors.black : (colors.$3 == null ? null : _color(colors.$3!.toARGB32()));
  final day = DateFormat('dd.MM.yy');
  return pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.center,
    children: [
      pw.Container(
        constraints: const pw.BoxConstraints(minWidth: 54, minHeight: 40),
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(5),
          border: border == null ? null : pw.Border.all(color: border),
        ),
        child: pw.Text(
          d.line,
          style: pw.TextStyle(fontSize: 22, color: fg, fontWeight: pw.FontWeight.bold),
        ),
      ),
      pw.SizedBox(width: 14),
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(d.stop.name, style: const pw.TextStyle(fontSize: 12)),
            pw.Text(t.towards(tt.destination), style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
            pw.Text(t.timetablePeriod(day.format(tt.from), day.format(tt.to)), style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    ],
  );
}

const _line = PdfColors.grey600;

pw.Widget _table(StopTimetable tt, double width) {
  const hourWidth = 30.0;
  pw.Widget cell(pw.Widget child) =>
      pw.Padding(padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 4.5), child: child);
  final strong = pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold);
  return pw.Table(
    border: pw.TableBorder.all(color: _line, width: 0.6),
    columnWidths: {
      0: const pw.FixedColumnWidth(hourWidth),
      for (var i = 1; i <= 3; i++) i: pw.FixedColumnWidth((width - hourWidth) / 3),
    },
    children: [
      pw.TableRow(
        children: [
          pw.SizedBox(),
          for (final name in [t.mondayToFriday, t.saturday, t.sundayAndHolidays]) cell(pw.Text(name, style: strong)),
        ],
      ),
      for (final (i, h) in tt.hours.indexed)
        pw.TableRow(
          decoration: i.isEven ? const pw.BoxDecoration(color: PdfColors.grey200) : null,
          children: [
            cell(pw.Text('${h % 24}', style: strong, textAlign: pw.TextAlign.right)),
            for (final column in tt.columns)
              cell(
                pw.Wrap(
                  spacing: 5,
                  runSpacing: 2,
                  children: [
                    for (final e in column[h] ?? const <TimetableEntry>[])
                      pw.Row(
                        mainAxisSize: pw.MainAxisSize.min,
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('${e.minute}'.padLeft(2, '0'), style: const pw.TextStyle(fontSize: 9.5)),
                          if (e.note != null) pw.Text(_mark(e.note!), style: const pw.TextStyle(fontSize: 6)),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
    ],
  );
}

/// a, b ... z, aa, ab ...
String _mark(int i) => i < 26 ? String.fromCharCode(97 + i) : '${_mark(i ~/ 26 - 1)}${_mark(i % 26)}';

String _noteText(StopTimetable tt, TimetableNote n, String Function(List<int>) days) {
  final town = tt.direction.stop.name.split(',').first;
  // At most four names: enough to recognise the way.
  String names(List<String> all) => [
    for (final s in all.take(4)) s.startsWith('$town, ') ? s.substring(town.length + 2) : s,
    if (all.length > 4) '…',
  ].join(', ');
  return [
    if (n.weekdays.isNotEmpty) t.onlyDays(days(n.weekdays)),
    if (n.destination case final to?) t.onlyTo(to),
    if (n.via.isNotEmpty) t.viaStops(names(n.via)),
    if (n.skips.isNotEmpty) t.withoutStops(names(n.skips)),
  ].join('; ');
}

List<pw.Widget> _notes(StopTimetable tt) {
  const style = pw.TextStyle(fontSize: 8);
  final weekday = DateFormat.E(t.localeName);
  // 4 January 2027 is a Monday.
  String days(List<int> w) => w.map((d) => weekday.format(DateTime(2027, 1, 3 + d)).replaceAll('.', '')).join(', ');
  pw.Widget text(String s) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Text(s, style: style),
  );
  return [
    if (tt.notes.isNotEmpty)
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Wrap(
          spacing: 12,
          runSpacing: 2,
          children: [
            for (final (i, n) in tt.notes.indexed) pw.Text('${_mark(i)}  ${_noteText(tt, n, days)}', style: style),
          ],
        ),
      ),
    // Where nothing runs on Sundays, "as on Sundays" would be a riddle.
    if (tt.likeSunday.isNotEmpty)
      text((tt.columns[2].isEmpty ? t.daysWithout : t.daysLikeSunday)(dateList(tt.likeSunday))),
    if (tt.likeSaturday.isNotEmpty) text(t.daysLikeSaturday(dateList(tt.likeSaturday))),
    if (tt.special.isNotEmpty) text(t.daysSpecial(dateList(tt.special))),
    if (tt.to.isBefore(tt.direction.feedEnd))
      pw.Text(
        t.otherTimetableFrom(DateFormat('dd.MM.yy').format(DateTime(tt.to.year, tt.to.month, tt.to.day + 1))),
        style: style.copyWith(fontWeight: pw.FontWeight.bold),
      ),
  ];
}

/// "24.12., 08.02.–19.02.": days in a row, weekends between them aside, as a range.
String dateList(List<DateTime> days) {
  final f = DateFormat('dd.MM.');
  final ranges = <(DateTime, DateTime, int)>[];
  for (final d in days) {
    if (ranges.isNotEmpty) {
      final (from, to, n) = ranges.last;
      var next = DateTime(to.year, to.month, to.day + 1);
      while (next.isBefore(d) && next.weekday > 5) {
        next = DateTime(next.year, next.month, next.day + 1);
      }
      if (!next.isBefore(d)) {
        ranges.last = (from, d, n + 1);
        continue;
      }
    }
    ranges.add((d, d, 1));
  }
  return [
    for (final (from, to, n) in ranges)
      if (n > 2) '${f.format(from)}–${f.format(to)}' else ...[f.format(from), if (n == 2) f.format(to)],
  ].join(', ');
}

/// The stops ahead on a line with the minutes to each: always one row, so on a very long line a
/// selection. Another way to the same place is a grey line below, with the letter of its note.
List<pw.Widget> _route(StopTimetable tt, Map<String, int> lines, double width) {
  const inset = 10.0, narrowest = 14.5, widest = 21.0;
  final route = tt.route;
  final town = route.first.$1.name.split(',').first;
  String short(String name) => name.startsWith('$town, ') ? name.substring(town.length + 2) : name;
  // The slanted names of the last stops reach about 2 points to the right per letter.
  final reach = [
    for (var k = 0; k < math.min(3, route.length); k++)
      short(route[route.length - 1 - k].$1.name).length * 2.0 + 8 - k * narrowest,
  ].reduce(math.max);
  final room = width - inset - reach;
  final most = room ~/ narrowest + 1;

  var parts = tt.other == null ? const <(int, int?, List<(Stop, int)>)>[] : detourParts(route, tt.other!.$2);
  // A second way back to the route that shares little with it would fill the row: its note has to do.
  final detours = parts.where((p) => p.$2 != null);
  if (detours.fold<int>(0, (n, p) => n + p.$3.length) > 8 || detours.length > 3) parts = const [];
  // Two branches share the room by their length.
  final ends = {for (final n in tt.notes) ?n.destination};
  List<(Stop, int)> own((int, int?, List<(Stop, int)>) part) {
    final (from, to, stops) = part;
    if (to != null) return stops;
    final share = most * stops.length ~/ (route.length + stops.length);
    if (route.length + stops.length <= most) return stops;
    final branch = [route[from], ...stops];
    return [for (final i in selectStops(branch, max: math.max(share, 3), lines: lines, ends: ends).skip(1)) branch[i]];
  }

  final others = [for (final p in parts) (p.$1, p.$2, own(p))];
  final shown = selectStops(
    route,
    max: most - others.fold<int>(0, (n, p) => n + p.$3.length),
    lines: lines,
    ends: ends,
    keep: {
      for (final (from, to, _) in others) ...{
        from,
        ?to,
        // One of the stops it passes by, or the grey line would go round nothing.
        if (to != null && to > from + 1) from + 1,
      },
    },
  );
  final total = route.length + parts.fold<int>(0, (n, p) => n + p.$3.length);

  // Left to right: (stop, minutes, index on the route, or null on the other way only).
  final row = <(Stop, int, int?)>[
    for (final i in shown) ...[
      (route[i].$1, route[i].$2, i),
      for (final (from, to, stops) in others)
        if (from == i && to != null)
          for (final (s, m) in stops) (s, m, null),
    ],
    // A branch comes after the end of the route.
    for (final (_, to, stops) in others)
      if (to == null)
        for (final (s, m) in stops) (s, m, null),
  ];
  final step = (room / math.max(row.length - 1, 1)).clamp(narrowest, widest);
  double x(int column) => inset + 4 + column * step;
  final columnOf = {for (final (c, (_, _, i)) in row.indexed) ?i: c};

  String label(int column) => column == 0 ? row.first.$1.name : short(row[column].$1.name);

  // Height of the slanted names, by the longest: about 4 points a letter, at 60 degrees.
  final longest = [for (var c = 0; c < row.length; c++) label(c).length].reduce(math.max);
  final labels = (longest * 3.4 + 16).clamp(50.0, 130.0);
  final line = labels + 3, below = labels + 27;
  final height = others.isEmpty ? labels + 22 : labels + 34;
  // A branch is as much the line's route as the other; a detour is only for some trips.
  final branches = others.any((p) => p.$2 == null);
  final grey = branches ? PdfColors.grey800 : PdfColors.grey600;

  void paint(PdfGraphics g, PdfPoint size) {
    // PDF counts from the bottom.
    double y(double top) => size.y - top;
    g.setLineWidth(1);
    for (var k = 0; k + 1 < shown.length; k++) {
      final from = x(columnOf[shown[k]]!), to = x(columnOf[shown[k + 1]]!);
      g.setStrokeColor(PdfColors.black);
      // Dashed: stops left out.
      g.setLineDashPattern(shown[k + 1] == shown[k] + 1 ? const [] : const [1.7, 1.8]);
      g.drawLine(from, y(line), to, y(line));
      g.strokePath();
    }
    g.setLineDashPattern(const []);
    for (final (a, b, _) in others) {
      final from = x(columnOf[a]!), to = b == null ? x(row.length - 1) : x(columnOf[b]!);
      // Down and up between the minutes of neighbouring stops.
      final bend = math.min(step, (to - from) / 2);
      g.setStrokeColor(grey);
      g.moveTo(from, y(line));
      g.curveTo(from + bend * 0.7, y(line), from + bend * 0.3, y(below), from + bend, y(below));
      if (b == null) {
        g.lineTo(to, y(below));
      } else {
        g.lineTo(to - bend, y(below));
        g.curveTo(to - bend * 0.3, y(below), to - bend * 0.7, y(line), to, y(line));
      }
      g.strokePath();
    }
    for (final (c, (_, _, i)) in row.indexed) {
      g.setFillColor(i == null ? grey : PdfColors.black);
      g.drawEllipse(x(c), y(i == null ? below : line), 3, 3);
      g.fillPath();
    }
  }

  return [
    pw.SizedBox(
      width: width,
      height: height,
      child: pw.Stack(
        overflow: pw.Overflow.visible,
        children: [
          pw.CustomPaint(size: PdfPoint(width, height), painter: paint),
          for (final (c, (_, minutes, i)) in row.indexed) ...[
            pw.Positioned(
              left: x(c) - 10,
              top: labels + 10,
              child: pw.SizedBox(
                width: 20,
                child: pw.Text(
                  '$minutes',
                  style: pw.TextStyle(fontSize: 8, color: i == null ? grey : PdfColors.black),
                  textAlign: pw.TextAlign.center,
                ),
              ),
            ),
            pw.Positioned(
              left: x(c) - 1,
              top: labels - 13,
              child: pw.Transform.rotate(
                angle: math.pi / 3,
                alignment: pw.Alignment.bottomLeft,
                child: pw.Text(label(c), style: pw.TextStyle(fontSize: 7.5, color: i == null ? grey : PdfColors.black)),
              ),
            ),
          ],
          if (tt.other?.$1 case final note?)
            for (final (_, to, _) in others)
              pw.Positioned(
                left: to == null ? x(row.length - 1) + 6 : x(columnOf[to]!) - 2,
                top: below - 4,
                child: pw.Text(_mark(note), style: pw.TextStyle(fontSize: 7.5, color: grey)),
              ),
          // With two branches the first has a letter too.
          if (branches)
            if (tt.notes.indexWhere((n) => n.destination == tt.destinations.first) case final note when note >= 0)
              pw.Positioned(
                left: x(columnOf[route.length - 1]!) + 6,
                top: line - 4,
                child: pw.Text(_mark(note), style: const pw.TextStyle(fontSize: 7.5)),
              ),
        ],
      ),
    ),
    if (row.length < total) pw.Text(t.stopsSelected(row.length, total), style: const pw.TextStyle(fontSize: 7)),
  ];
}
