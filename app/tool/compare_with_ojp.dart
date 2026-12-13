// Samples departure boards of the offline timetable against OJP (the
// official Swiss timetable service behind the SBB app's data) and reports
// departures that only one side has. Needs the API key in secrets.json and an
// unpacked pack:
//
//   PACK=/path/to/switzerland.sqlite STOPS=120 [EXTRA=ref,ref] [TIMES=iso,iso] \
//     flutter test tool/compare_with_ojp.dart
//
// Writes the report to $REPORT (default build/ojp_comparison.md).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wemlin/data/ojp_client.dart';
import 'package:wemlin/data/repository.dart';
import 'package:wemlin/data/timetable_db.dart';
import 'package:wemlin/models.dart';
import 'package:wemlin/util/text.dart';

const tolerance = Duration(seconds: 90);

String lineKey(String l) => l.replaceAll(' ', '').toLowerCase();
String place(String d) => normalizeName(d.split(',').first).split(' ').first;
String hm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

void main() {
  test('compare boards with OJP', () async {
    final env = Platform.environment;
    sqfliteFfiInit();
    final db = await TimetableDb.open(env['PACK']!, factory: databaseFactoryFfi);
    final token = (jsonDecode(File('secrets.json').readAsStringSync()) as Map)['OJP_TOKEN'] as String;
    final ojp = OjpClient(token: token, timeout: const Duration(seconds: 20));
    final nStops = int.parse(env['STOPS'] ?? '100');

    // Random stops with departures, plus a few big ones; fixed seed.
    final raw = await databaseFactoryFfi.openDatabase(env['PACK']!, options: OpenDatabaseOptions(readOnly: true));
    final all = [
      for (final r in await raw.rawQuery(
        'SELECT ref, name FROM stops WHERE id IN (SELECT stop_id FROM pattern_stops WHERE board = 1) ORDER BY ref',
      ))
        (r['ref'] as String, r['name'] as String),
    ];
    final rnd = Random(42);
    final stops = <(String, String)>[
      ('ch:1:sloid:3000', 'Zürich HB'),
      ('ch:1:sloid:7000', 'Bern'),
      ('ch:1:sloid:2890', 'Merenschwand, Zentrum'),
      for (var i = 0; i < nStops; i++) all[rnd.nextInt(all.length)],
      // EXTRA=ref,ref: stops to check as well
      for (final ref in (env['EXTRA'] ?? '').split(',').where((r) => r.isNotEmpty)) (ref, ref),
    ];
    // TIMES=2027-07-10T10:00,...: when to look; by default a few days after the timetable change
    final times = env['TIMES'] != null
        ? env['TIMES']!.split(',').map(DateTime.parse).toList()
        : [
            DateTime(2026, 12, 14, 7, 30),
            DateTime(2026, 12, 16, 14, 0),
            DateTime(2026, 12, 19, 10, 0),
            DateTime(2026, 12, 20, 18, 0),
          ];

    final out = StringBuffer('# Offline timetable vs OJP\n\n');
    var boards = 0, matched = 0, onlyOjp = 0, onlyOurs = 0, errors = 0, perfect = 0;
    final problems = <String>[];
    for (final (i, (ref, name)) in stops.indexed) {
      final from = times[i % times.length];
      StopEventResult r;
      try {
        r = await ojp.departures(ref, from: from, limit: 20);
      } catch (e) {
        errors++;
        continue;
      } finally {
        await Future<void>.delayed(const Duration(milliseconds: 1200)); // stay well under the rate limit
      }
      final theirs = dropPlanCopies(r.departures).where((d) => !d.planned.isBefore(from)).toList();
      if (theirs.isEmpty) {
        final mine = await db.departures(ref, from, from.add(const Duration(hours: 2)));
        if (mine.isNotEmpty) {
          problems.add('$name ($ref) ${from.toIso8601String().substring(0, 16)}: OJP none, we ${mine.length}');
        }
        continue;
      }
      // Compare up to the last OJP departure (OJP stops after 20).
      final until = theirs.map((d) => d.planned).reduce((a, b) => a.isAfter(b) ? a : b);
      // OJP cuts off after 20: other departures in its last minute may be missing.
      final cutoff = until.subtract(tolerance);
      theirs.removeWhere((d) => d.planned.isAfter(cutoff));
      final mine = await db.departures(ref, from, cutoff);
      boards++;
      final left = [...mine];
      final missing = <Departure>[];
      for (final t in theirs) {
        final j = left.indexWhere(
          (m) => lineKey(m.line) == lineKey(t.line) && m.planned.difference(t.planned).abs() <= tolerance,
        );
        if (j >= 0) {
          left.removeAt(j);
          matched++;
        } else {
          missing.add(t);
        }
      }
      onlyOjp += missing.length;
      onlyOurs += left.length;
      if (missing.isEmpty && left.isEmpty) {
        perfect++;
      } else {
        problems.add(
          '$name ($ref) ${from.toIso8601String().substring(0, 16)}: ${theirs.length} OJP / ${mine.length} ours\n'
          '${missing.map((d) => '  - only OJP: ${hm(d.planned)} ${d.line} ${d.destination}').join('\n')}'
          '${missing.isNotEmpty && left.isNotEmpty ? '\n' : ''}'
          '${left.map((d) => '  - only ours: ${hm(d.planned)} ${d.line} ${d.destination}').join('\n')}',
        );
      }
    }
    out
      ..writeln('Stops sampled: ${stops.length}; boards compared: $boards; identical: $perfect; OJP errors: $errors')
      ..writeln('Departures matched: $matched; only in OJP: $onlyOjp; only in ours: $onlyOurs\n')
      ..writeln('## Differences\n')
      ..writeln(problems.map((p) => '- $p').join('\n'));
    final report = File(env['REPORT'] ?? 'build/ojp_comparison.md')..writeAsStringSync(out.toString());
    // ignore: avoid_print
    print(out.toString().split('## Differences').first);
    // ignore: avoid_print
    print('report: ${report.absolute.path}');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
