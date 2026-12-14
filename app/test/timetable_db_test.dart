// Runs the offline queries against packs built by the real pipeline: the
// phone pack and the web copy (test/fixtures/mini*.sqlite, see
// pipeline/make_test_fixture.py). Both must answer the same.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:takto/data/timetable_db.dart';
import 'package:takto/models.dart';
import 'package:takto/util/text.dart';

const hb = 'ch:1:sloid:91000';
const central = 'ch:1:sloid:91001';

void main() {
  for (final fixture in ['mini.sqlite', 'mini_web.sqlite']) {
    group(fixture, () {
      late TimetableDb db;

      setUpAll(() async {
        sqfliteFfiInit();
        db = await TimetableDb.open(File('test/fixtures/$fixture').absolute.path, factory: databaseFactoryFfi);
      });

      tearDownAll(() => db.close());

      test('meta', () {
        expect(db.feedStart, DateTime(2026, 12, 7));
        expect(db.feedEnd, DateTime(2026, 12, 20));
        expect(db.covers(DateTime(2026, 12, 20, 23)), isTrue);
        expect(db.covers(DateTime(2026, 12, 21)), isFalse);
      });

      test('search ignores accents, case and punctuation', () async {
        final r = await db.search('zurich BAHNHOF');
        expect(r.map((s) => s.ref), [hb]);
        expect((await db.search('Zürich')).length, 3);
        expect(await db.search('tiefen'), isNotEmpty); // word inside the name
        expect(normalizeName('Zürich, Bahnhofplatz/HB'), 'zurich bahnhofplatz hb');
      });

      test('nearby sorts by distance and respects the radius', () async {
        final r = await db.nearby(47.3770, 8.5400, radius: 500);
        expect(r.map((s) => s.ref), [hb, central]);
        expect(r.first.distance, lessThan(1));
        expect(r[1].distance, closeTo(300, 10));
      });

      test('weekday departures with line, mode and destination', () async {
        final r = await db.departures(central, DateTime(2026, 12, 8, 7), DateTime(2026, 12, 8, 9));
        expect(r.map((d) => d.planned), [DateTime(2026, 12, 8, 8, 2), DateTime(2026, 12, 8, 8, 17)]);
        expect(r.first.line, '4');
        expect(r.first.mode, TransportMode.tram);
        expect(r.first.destination, 'Tiefenbrunnen');
        expect(r.first.realtime, isFalse);
      });

      test('holiday Monday runs the weekend service', () async {
        final r = await db.departures(central, DateTime(2026, 12, 14, 7), DateTime(2026, 12, 14, 10));
        expect(r.map((d) => d.planned), [DateTime(2026, 12, 14, 9, 2)]);
      });

      test('trips after midnight belong to the previous service day', () async {
        final r = await db.departures(central, DateTime(2026, 12, 9, 0, 0), DateTime(2026, 12, 9, 1, 0));
        expect(r.map((d) => d.planned), [DateTime(2026, 12, 9, 0, 32)]);
        expect(r.single.offlineTrip!.serviceDay, DateTime(2026, 12, 8));
      });

      test('frequency-based trips are expanded', () async {
        final r = await db.departures(hb, DateTime(2026, 12, 8, 6), DateTime(2026, 12, 8, 7));
        expect(r.where((d) => d.line == '9').map((d) => d.planned.minute), [3, 23, 43]);
      });

      test('lines at stops: only where they depart, sorted, unknown stops left out', () async {
        final r = await db.linesAt([hb, 'ch:1:sloid:91002', '8001093', 'nowhere']);
        expect(r[hb]!.map((l) => l.line), ['4', '9']);
        expect(r[hb]!.first.mode, TransportMode.tram);
        expect(r['8001093']!.single.line, '32');
        expect(r['8001093']!.single.mode, TransportMode.bus);
        // Every line ends at Tiefenbrunnen or may not be boarded there: nothing to change to.
        expect(r.containsKey('ch:1:sloid:91002'), isFalse);
        expect(r.containsKey('nowhere'), isFalse);
      });

      test('offline trip lists all stops with times', () async {
        final d = (await db.departures(central, DateTime(2026, 12, 8, 8), DateTime(2026, 12, 8, 8, 5))).single;
        final t = await db.trip(d.offlineTrip!);
        expect(t.source, DataSource.offline);
        expect(t.calls.map((c) => c.stop.name), ['Zürich Bahnhofplatz/HB', 'Zürich Central', 'Zürich Tiefenbrunnen']);
        expect(t.calls.first.plannedArrival, isNull);
        expect(t.calls[1].plannedDeparture, DateTime(2026, 12, 8, 8, 2));
        expect(t.calls.last.plannedDeparture, isNull);
        expect(t.calls.last.plannedArrival, DateTime(2026, 12, 8, 8, 10));
      });
    });
  }
}
