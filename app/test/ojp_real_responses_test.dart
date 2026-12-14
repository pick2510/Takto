// Parser and board logic against real OJP 2.0 answers, recorded on 13 Dec 2026
// (test/fixtures/ojp_*.xml).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:takto/data/ojp_client.dart';
import 'package:takto/data/repository.dart';
import 'package:takto/ui/train_features.dart';
import 'package:takto/ui/train_glyphs.dart';
import 'package:takto/models.dart';
import 'package:xml/xml.dart';

XmlDocument fixture(String name) => XmlDocument.parse(File('test/fixtures/$name').readAsStringSync());

void main() {
  test('tram stop: lines, modes, destinations', () {
    final r = parseStopEvents(fixture('ojp_stauffacher.xml'));
    expect(r.departures, hasLength(5));
    final d = r.departures.first;
    expect(d.line, '17');
    expect(d.mode, TransportMode.tram);
    expect(d.category, 'T');
    expect(d.destination, 'Zürich, Werdhölzli');
    expect(d.journeyRef, startsWith('ch:1:sjyid:'));
    expect(d.operatingDay, '2026-12-13');
  });

  test('station: trains, real-time, platforms, alerts', () {
    final r = parseStopEvents(fixture('ojp_zurich_hb.xml'));
    expect(r.departures, hasLength(40));
    expect(r.departures.map((d) => d.mode).toSet(), containsAll([TransportMode.train, TransportMode.suburban]));
    expect(r.departures.where((d) => d.estimated != null), isNotEmpty);
    final s15 = r.departures.firstWhere((d) => d.line == 'S15');
    expect((s15.plannedQuay, s15.estimatedQuay), ('41/42', '42'));
    expect(s15.quayChanged, isFalse); // narrowed, not changed
    expect(r.situations.values.single.summary, contains('RE75'));
  });

  test('trains: features and expected occupancy per class', () {
    final r = parseStopEvents(fixture('ojp_zurich_hb.xml'));
    final ic8 = r.departures.firstWhere((d) => d.line == 'IC8');
    expect(ic8.features.map((f) => f.code), ['A__FS', 'A__BZ', 'A__FA', 'A__RZ', 'A__NF', 'A___R', 'A__WR']);
    expect(ic8.features.last.text, isNotEmpty);
    expect((ic8.occupancyFirst, ic8.occupancySecond), (Occupancy.low, Occupancy.medium)); // "secondClass " padded
    // The exit side at this stop is no feature of the train.
    expect(r.departures.expand((d) => d.features).where((f) => f.code.contains('InfoCall')), isEmpty);
    // The board shows what sets a train apart, one per group, in a fixed order.
    expect(boardFeatures(ic8.features).map((f) => f.$1), [
      TrainGlyph.restaurant,
      TrainGlyph.playArea,
      TrainGlyph.quietZone,
      TrainGlyph.businessZone,
    ]);
    final s8 = r.departures.firstWhere((d) => d.line == 'S8');
    expect(boardFeatures(s8.features), isEmpty); // low-floor only: on nearly every train
  });

  test('an alert on every departure is shown once for the stop', () {
    final r = parseStopEvents(fixture('ojp_zurich_hb.xml'));
    final b = boardWithSituations(
      const Stop(ref: 'ch:1:sloid:3000', name: 'Zürich HB'),
      r.departures,
      r.situations.values,
    );
    expect(b.situations, hasLength(1));
    expect(b.departures.every((d) => d.situations.isEmpty), isTrue);
  });

  test('journey: all calls in order, station refs', () {
    final t = parseTripInfo(fixture('ojp_trip.xml'));
    expect(t.calls, hasLength(27));
    expect(t.calls.first.stop.name, 'Zürich, Kappeli');
    expect(t.calls.first.stop.ref, 'ch:1:sloid:91222');
    expect(t.calls.last.stop.name, 'Zürich, Werdhölzli');
    expect(t.calls.any((c) => c.stop.name == 'Zürich, Stauffacher'), isTrue);
  });

  test('stop search', () {
    final l = parseLocations(fixture('ojp_search_bern.xml'));
    expect(l.first.ref, 'ch:1:sloid:7000');
    expect(l.first.name, 'Bern');
    expect(l.first.lat, closeTo(46.949, 0.001));
  });
}
