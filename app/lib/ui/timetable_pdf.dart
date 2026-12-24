import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/stop_timetable.dart';
import '../l10n/l10n.dart';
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
  final title = '${d.stop.name}, ${d.line}, ${t.towards(d.destination)}';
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
String timetableFileName(LineDirection d) =>
    '${'${d.stop.name} - ${d.line} - ${d.destination}'.replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ')}.pdf';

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
            pw.Text(t.towards(d.destination), style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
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
            for (final (i, n) in tt.notes.indexed)
              pw.Text(
                '${_mark(i)}  ${[if (n.weekdays.isNotEmpty) t.onlyDays(days(n.weekdays)), if (n.destination case final to?) t.onlyTo(to)].join(', ')}',
                style: style,
              ),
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

const _step = 21.0, _inset = 10.0;

/// The stops ahead on a line with the minutes to each: always one row, so on a long line a selection.
List<pw.Widget> _route(StopTimetable tt, Map<String, int> lines, double width) {
  final route = tt.direction.route;
  final shown = selectStops(
    route,
    // Room at the right for the slanted name of the last stop.
    max: (width - _inset - 45) ~/ _step,
    lines: lines,
    ends: {for (final n in tt.notes) ?n.destination},
  );
  final town = route.first.$1.name.split(',').first;
  String short(int i) {
    final name = route[i].$1.name;
    return i > 0 && name.startsWith('$town, ') ? name.substring(town.length + 2) : name;
  }

  // Height of the slanted names, by the longest: about 4 points a letter, at 60 degrees.
  final labels = (shown.map((i) => short(i).length).reduce(math.max) * 3.4 + 16).clamp(50.0, 130.0);
  return [
    pw.SizedBox(
      width: width,
      height: labels + 22,
      child: pw.Stack(
        overflow: pw.Overflow.visible,
        children: [
          for (final (x, i) in shown.indexed) ...[
            if (x + 1 < shown.length)
              if (shown[x + 1] == i + 1)
                pw.Positioned(
                  left: _inset + x * _step + 4,
                  top: labels + 2.5,
                  child: pw.Container(width: _step, height: 1, color: PdfColors.black),
                )
              else
                // Stops left out.
                for (var dash = 0; dash < 4; dash++)
                  pw.Positioned(
                    left: _inset + x * _step + 9 + dash * 3.5,
                    top: labels + 2.5,
                    child: pw.Container(width: 1.7, height: 1, color: PdfColors.black),
                  ),
            pw.Positioned(
              left: _inset + x * _step + 1,
              top: labels,
              child: pw.Container(
                width: 6,
                height: 6,
                decoration: const pw.BoxDecoration(color: PdfColors.black, shape: pw.BoxShape.circle),
              ),
            ),
            pw.Positioned(
              left: _inset + x * _step - 6,
              top: labels + 10,
              child: pw.SizedBox(
                width: 20,
                child: pw.Text(
                  '${route[i].$2}',
                  style: const pw.TextStyle(fontSize: 8),
                  textAlign: pw.TextAlign.center,
                ),
              ),
            ),
            pw.Positioned(
              left: _inset + x * _step + 3,
              top: labels - 13,
              child: pw.Transform.rotate(
                angle: math.pi / 3,
                alignment: pw.Alignment.bottomLeft,
                child: pw.Text(short(i), style: const pw.TextStyle(fontSize: 7.5)),
              ),
            ),
          ],
        ],
      ),
    ),
    if (shown.length < route.length)
      pw.Text(t.stopsSelected(shown.length, route.length), style: const pw.TextStyle(fontSize: 7)),
  ];
}
