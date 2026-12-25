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

      test('search puts names with the typed words as whole words first', () async {
        if (db.webLayout) return; // the server ranks for the web
        final path = '${Directory.systemTemp.createTempSync('takto_search').path}/pack.sqlite';
        File('test/fixtures/$fixture').copySync(path);
        final raw = await databaseFactoryFfi.openDatabase(path);
        for (final (i, name) in [
          'Mengen, Bahnhof',
          'Engelberg, Bahnhof',
          'Zürich Enge, Bahnhof',
          'Meilen, Zur Au',
        ].indexed) {
          await raw.insert('stops', {
            'id': 9000 + i,
            'ref': 'x$i',
            'name': name,
            'norm': normalizeName(name),
            'lat': 47.0,
            'lon': 8.0,
          });
        }
        await raw.close();
        final own = await TimetableDb.open(path, factory: databaseFactoryFfi);
        Future<List<String>> names(String q) async => [for (final s in await own.search(q)) s.name];
        expect(await names('bahnhof enge'), ['Zürich Enge, Bahnhof', 'Engelberg, Bahnhof', 'Mengen, Bahnhof']);
        expect((await names('enge')).first, 'Zürich Enge, Bahnhof');
        // Still typing "Zürich".
        expect((await names('zur')).first, startsWith('Zürich'));
        expect((await names('zur')).last, 'Meilen, Zur Au');
        await own.close();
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

      test('arrivals: at a terminus, from where, and not where a trip starts', () async {
        if (db.webLayout) {
          expect(db.hasArrivals, isFalse);
          return;
        }
        final (from, to) = (DateTime(2026, 12, 8, 7, 59), DateTime(2026, 12, 8, 8, 20));
        final leaving = (await db.departures(hb, from, to)).firstWhere((d) => d.planned == DateTime(2026, 12, 8, 8));
        final calls = (await db.trip(leaving.offlineTrip!)).calls;
        final last = calls.last;
        final there = (await db.departures(
          last.stop.ref,
          from,
          last.plannedArrival!,
          arrivals: true,
        )).firstWhere((d) => d.planned == last.plannedArrival && d.line == leaving.line);
        expect((there.origin, there.arrival), (calls.first.stop.name, true));
        // Nobody arrives where the trip starts, and no departures where it ends.
        expect(
          (await db.departures(
            calls.first.stop.ref,
            from,
            to,
            arrivals: true,
          )).where((d) => d.offlineTrip!.patternId == leaving.offlineTrip!.patternId),
          isEmpty,
        );
        expect(
          (await db.departures(
            last.stop.ref,
            from,
            last.plannedArrival!,
          )).where((d) => d.offlineTrip!.patternId == leaving.offlineTrip!.patternId),
          isEmpty,
        );
      });

      test('features and occupancy forecast of a trip', () async {
        final r = await db.departures(hb, DateTime(2026, 12, 8, 7, 59), DateTime(2026, 12, 8, 8, 20));
        final t1 = r.firstWhere((d) => d.planned == DateTime(2026, 12, 8, 8));
        // The other one is t2's duplicate kept on Tuesdays (08:14), with neither.
        final t2 = r.firstWhere((d) => d != t1);
        expect(t1.features.map((f) => f.code), ['A__NF', 'A__VR', 'A__WR']);
        expect(t1.features.first.text, isEmpty); // the UI shows the localized text
        expect((t1.occupancyFirst, t1.occupancySecond), (Occupancy.low, Occupancy.medium));
        expect(t2.features, isEmpty);
        expect((t2.occupancyFirst, t2.occupancySecond), (null, null));

        // From the next stop on, the forecast of that stop.
        final next = await db.departures(central, DateTime(2026, 12, 8, 8), DateTime(2026, 12, 8, 8, 5));
        expect((next.single.occupancyFirst, next.single.occupancySecond), (null, Occupancy.high));

        // The same train number on Saturday is another trip, with its own forecast.
        final sat = await db.departures(hb, DateTime(2026, 12, 12, 9), DateTime(2026, 12, 12, 9, 1));
        expect((sat.single.occupancyFirst, sat.single.occupancySecond), (Occupancy.medium, Occupancy.low));

        // No forecast for days it does not cover.
        final later = await db.departures(hb, DateTime(2026, 12, 15, 7, 59), DateTime(2026, 12, 15, 8, 1));
        expect(later.single.features, isNotEmpty);
        expect(later.single.occupancyFirst, isNull);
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

  test('HRDF codes become OJP attribute codes', () {
    expect(featureCode('WR'), 'A__WR');
    expect(featureCode('R'), 'A___R');
    expect(featureCode('2'), 'A___2');
  });
}
