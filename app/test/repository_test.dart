// Checks that the repository keeps API usage low: caching, de-duplication,
// and filling long windows from the offline timetable.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:takto/data/store/pack_store_io.dart';
import 'package:takto/data/ojp_client.dart';
import 'package:takto/data/pack_manager.dart';
import 'package:takto/data/repository.dart';
import 'package:takto/data/settings_store.dart';
import 'package:takto/data/timetable_db.dart';
import 'package:takto/models.dart';

const central = Stop(ref: 'ch:1:sloid:91001', name: 'Zürich Central');

class FakePacks extends PackManager {
  FakePacks(this._fakeDb) : super(store: FilePackStore(() async => Directory.systemTemp));
  final TimetableDb? _fakeDb;

  @override
  TimetableDb? get db => _fakeDb;

  @override
  Future<TimetableDb?> timetable() async => _fakeDb;
}

/// An OJP answer with [n] tram departures every minute from 07:00 on Tue 8 Dec 2026.
String stopEvents(int n) {
  final results = StringBuffer();
  for (var i = 0; i < n; i++) {
    final t = DateTime(2026, 12, 8, 7, i).toUtc().toIso8601String();
    results.write('''
<StopEventResult><StopEvent>
 <ThisCall><CallAtStop><ServiceDeparture><TimetabledTime>$t</TimetabledTime></ServiceDeparture></CallAtStop></ThisCall>
 <Service><Mode><PtMode>tram</PtMode></Mode><PublishedServiceName><Text>4</Text></PublishedServiceName>
  <DestinationText><Text>Tiefenbrunnen</Text></DestinationText></Service>
</StopEvent></StopEventResult>''');
  }
  return '''<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
<OJPResponse><siri:ServiceDelivery><OJPStopEventDelivery>$results</OJPStopEventDelivery></siri:ServiceDelivery></OJPResponse></OJP>''';
}

void main() {
  late TimetableDb db;
  late DateTime now;
  late int requests;

  setUpAll(() async {
    sqfliteFfiInit();
    db = await TimetableDb.open(File('test/fixtures/mini.sqlite').absolute.path, factory: databaseFactoryFfi);
  });
  tearDownAll(() => db.close());

  Future<DefaultRepository> repo({TimetableDb? offline, String token = 'key', int results = 40}) async {
    SharedPreferences.setMockInitialValues({'ojpToken': token});
    now = DateTime(2026, 12, 8, 7, 0);
    requests = 0;
    final client = MockClient((_) async {
      requests++;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      return http.Response(stopEvents(results), 200, headers: {'content-type': 'application/xml; charset=utf-8'});
    });
    return DefaultRepository(
      FakePacks(offline),
      await SettingsStore.load(),
      clientFactory: (t, e) => OjpClient(token: t, httpClient: client),
      clock: () => now,
    );
  }

  test('a stop is fetched once per 30 s', () async {
    final r = await repo();
    await r.departures(central);
    now = now.add(const Duration(seconds: 20));
    final b = await r.departures(central);
    expect(requests, 1);
    expect(b.source, DataSource.live);
    // departures that left in the meantime are dropped from the cached answer
    expect(b.departures.first.planned, DateTime(2026, 12, 8, 7, 0));
    now = now.add(const Duration(seconds: 15));
    await r.departures(central);
    expect(requests, 2);
  });

  test('simultaneous requests (favorites preview + board) share one call', () async {
    final r = await repo();
    await Future.wait([r.departures(central), r.departures(central), r.departures(central)]);
    expect(requests, 1);
  });

  test('arrivals and departures of a stop are cached apart', () async {
    final r = await repo();
    await r.departures(central);
    await r.departures(central, arrivals: true);
    expect(requests, 2);
    await r.departures(central);
    await r.departures(central, arrivals: true);
    expect(requests, 2);
  });

  test('pull to refresh bypasses the cache', () async {
    final r = await repo();
    await r.departures(central);
    await r.departures(central, refresh: true);
    expect(requests, 2);
  });

  test('longer windows reuse the live answer and continue from the timetable', () async {
    final r = await repo(offline: db);
    await r.departures(central);
    final b = await r.departures(central, window: const Duration(hours: 24));
    expect(requests, 1);
    expect(b.source, DataSource.live);
    final live = b.departures.where((d) => d.realtime).toList();
    final timetable = b.departures.where((d) => !d.realtime).toList();
    expect(live, hasLength(40));
    expect(live.last.planned, DateTime(2026, 12, 8, 7, 39));
    expect(timetable.map((d) => d.planned), [
      DateTime(2026, 12, 8, 8, 2),
      DateTime(2026, 12, 8, 8, 17),
      DateTime(2026, 12, 9, 0, 32),
    ]);
  });

  test('without an offline timetable a long window asks for more results', () async {
    final r = await repo(results: 120);
    await r.departures(central);
    await r.departures(central, window: const Duration(hours: 24));
    expect(requests, 2);
  });

  test('no key: offline timetable, no API calls', () async {
    final r = await repo(offline: db, token: '');
    now = DateTime(2026, 12, 8, 8, 0);
    final b = await r.departures(central);
    expect(b.source, DataSource.offline);
    expect(b.departures.first.planned, DateTime(2026, 12, 8, 8, 2));
    expect(requests, 0);
  });

  test('through the proxy: no key in the app; a key of your own goes straight to OJP', () async {
    final seen = <(Uri, String?)>[];
    final client = MockClient((req) async {
      seen.add((req.url, req.headers['Authorization']));
      return http.Response(stopEvents(40), 200, headers: {'content-type': 'application/xml; charset=utf-8'});
    });
    SharedPreferences.setMockInitialValues({});
    final settings = await SettingsStore.load()
      ..proxy = 'https://proxy.example/ojp';
    final r = DefaultRepository(
      FakePacks(null),
      settings,
      clientFactory: (t, e) =>
          e == null ? OjpClient(token: t, httpClient: client) : OjpClient(token: t, endpoint: e, httpClient: client),
      clock: () => now,
    );
    expect((await r.departures(central)).source, DataSource.live);
    expect(seen.single, (Uri.parse('https://proxy.example/ojp'), null));

    settings.ojpToken = 'mine';
    await r.departures(central);
    expect(seen.last, (Uri.parse('https://api.opentransportdata.swiss/ojp20'), 'Bearer mine'));
  });

  test('offline search and nearby never call the API', () async {
    final r = await repo(offline: db);
    expect(await r.search('central'), isNotEmpty);
    expect(await r.nearby(47.377, 8.544), isNotEmpty);
    expect(requests, 0);
  });

  test('where the timetable is slow to read (web), search asks the server first and the timetable after', () async {
    SharedPreferences.setMockInitialValues({'ojpToken': 'key'});
    var answer = File('test/fixtures/ojp_search_bern.xml').readAsStringSync();
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response(answer, 200, headers: {'content-type': 'application/xml; charset=utf-8'});
    });
    final r = DefaultRepository(
      FakePacks(db),
      await SettingsStore.load(),
      clientFactory: (t, e) => OjpClient(token: t, httpClient: client),
      liveLookupsFirst: true,
    );
    final live = await r.search('bern');
    expect(calls, 1);
    expect(live, isNotEmpty);
    expect(live.any((s) => s.name.contains('Bern')), isTrue);
    // the server finds nothing (or fails): the timetable still answers
    answer = '<OJP xmlns="http://www.vdv.de/ojp"/>';
    expect(await r.search('central'), isNotEmpty);
    expect(calls, 2);
  });

  test('stops around a stop: nearest first, without the stop itself, position looked up if missing', () async {
    final r = await repo(offline: db);
    // No position, as stops from live data may come.
    final around = await r.around(const Stop(ref: 'ch:1:sloid:91000', name: 'Zürich Bahnhofplatz/HB'));
    expect(around.map((s) => s.name), ['Zürich Central']); // ~300 m; Tiefenbrunnen is 3 km away
    expect(around.first.distance, lessThan(400));
    expect(requests, 0);
  });

  test('a stop-wide alert stays at the top when timetable departures are appended', () {
    final live = [
      for (var i = 0; i < 4; i++)
        Departure(
          line: 'S$i',
          mode: TransportMode.suburban,
          destination: 'x',
          planned: DateTime(2026, 12, 8, 7, i),
          realtime: true,
          situations: const [Situation(id: 'a', summary: 'station notice')],
        ),
    ];
    final timetable = [
      for (var i = 0; i < 10; i++)
        Departure(line: 'T', mode: TransportMode.tram, destination: 'y', planned: DateTime(2026, 12, 8, 9, i)),
    ];
    final b = boardWithSituations(
      central,
      [...live, ...timetable],
      const [Situation(id: 'a', summary: 'station notice')],
    );
    expect(b.situations.map((s) => s.id), ['a']);
    expect(b.departures.every((d) => d.situations.isEmpty), isTrue);
  });

  test('a trip OJP lists twice (timetable and operator copy) shows once', () {
    Departure dep(String dest, String ref, {int min = 34}) => Departure(
      line: '217',
      mode: TransportMode.bus,
      destination: dest,
      planned: DateTime(2026, 12, 13, 12, min),
      journeyRef: ref,
    );
    final deps = dropDuplicateTrips([
      dep('Affoltern a.A., Bhf.', 'ch:1:sjyid:100602:546d'),
      dep('Affoltern a.A., Bahnhof', 'ch:1:sjyid:100602:plan:afd0'),
      dep('Muri AG, Bahnhof', 'ch:1:sjyid:100602:plan:111a'), // no operator copy: kept
      dep('Muri AG, Bahnhof', 'ch:1:sjyid:100602:4667', min: 23),
    ]);
    expect(deps.map((d) => d.journeyRef), [
      'ch:1:sjyid:100602:546d',
      'ch:1:sjyid:100602:plan:111a',
      'ch:1:sjyid:100602:4667',
    ]);
  });

  test('copies of a trip are matched by planned start, not by time at the stop (PostAuto 217, 13 Dec 2026)', () {
    const toMuri = 'ch:1:sloid:73178>ch:1:sloid:72744';
    Departure dep(String ref, DateTime planned, {DateTime? estimated, String? run, DateTime? start}) => Departure(
      line: '217',
      destination: 'Muri AG, Bahnhof',
      mode: TransportMode.bus,
      planned: planned,
      estimated: estimated,
      journeyRef: 'ch:1:sjyid:100602:$ref',
      trainNumber: run,
      route: toMuri,
      startTime: start,
    );
    DateTime at(int h, int m, [int s = 0]) => DateTime(2026, 12, 13, h, m, s);
    final deps = dropDuplicateTrips([
      // Merenschwand: three copies, planned times close together.
      dep('plan:9467', at(17, 23), run: '21723', start: at(17, 10)),
      dep('7c83', at(17, 23, 54), run: '21723', start: at(17, 10)),
      dep('itcs-dispo:75f7', at(17, 22, 30), estimated: at(17, 27, 18), start: at(17, 10)),
      // Muri AG, Egg: the dispatch copy's planned time 2:12 off, and the bus left
      // its first stop late (estimated): only the planned start counts.
      dep('plan:c1', at(18, 31), run: '21725', start: at(18, 10)),
      dep('c2', at(18, 31, 24), run: '21725', start: at(18, 10)),
      dep('itcs-dispo:c3', at(18, 29, 12), estimated: at(18, 33, 42), start: at(18, 10)),
      // The next hour, no dispatch copy: timetable and operator by run number, even without start times.
      dep('plan:bcff', at(19, 31), run: '21727'),
      dep('0d26', at(19, 31, 24), run: '21727'),
      // Two buses a minute apart with their own run numbers are two buses.
      dep('aaaa', at(20, 31), run: '21729'),
      dep('bbbb', at(20, 32), run: '21731'),
    ]);
    expect(deps.map((d) => d.journeyRef!.substring(18)), ['itcs-dispo:75f7', 'itcs-dispo:c3', '0d26', 'aaaa', 'bbbb']);
    expect(deps.first.copyRefs.map((r) => r.substring(18)), ['7c83', 'plan:9467']);
    expect(deps[1].copyRefs.map((r) => r.substring(18)), ['c2', 'plan:c1']);
  });

  test('the kept copy of a trip takes features and occupancy from another copy', () {
    Departure dep(String ref, {List<TrainFeature> features = const [], Occupancy? second}) => Departure(
      line: 'IR35',
      destination: 'Chur',
      mode: TransportMode.train,
      planned: DateTime(2026, 12, 14, 9, 7),
      estimated: ref.contains('plan') ? null : DateTime(2026, 12, 14, 9, 9),
      journeyRef: 'ch:1:sjyid:100001:$ref',
      trainNumber: '1777',
      features: features,
      occupancySecond: second,
    );
    final deps = dropDuplicateTrips([
      dep('live'),
      dep('plan:1', features: const [TrainFeature('A__SN', 'Minibar')], second: Occupancy.medium),
    ]);
    expect(deps.single.journeyRef, endsWith('live'));
    expect(deps.single.features.single.code, 'A__SN');
    expect(deps.single.occupancySecond, Occupancy.medium);
  });

  test('a dispatch copy with another planned start stays a row of its own', () {
    Departure dep(String ref, DateTime start) => Departure(
      line: '217',
      destination: 'Muri AG, Bahnhof',
      mode: TransportMode.bus,
      planned: start.add(const Duration(minutes: 19)),
      journeyRef: 'ch:1:sjyid:100602:$ref',
      route: 'a>b',
      startTime: start,
    );
    final deps = dropDuplicateTrips([
      dep('plan:1', DateTime(2026, 12, 13, 18, 10)),
      dep('itcs-dispo:2', DateTime(2026, 12, 13, 18, 11)),
    ]);
    expect(deps.length, 2);
  });

  test("the live copy of a trip has no stops: they come from a merged copy, with its delay", () async {
    SharedPreferences.setMockInitialValues({'ojpToken': 'key'});
    final asked = <String>[];
    String call(String name, String time) =>
        '<OnwardCall><siri:StopPointRef>$name</siri:StopPointRef><StopPointName><Text>$name</Text></StopPointName>'
        '<ServiceDeparture><TimetabledTime>$time</TimetabledTime></ServiceDeparture></OnwardCall>';
    final client = MockClient((req) async {
      final dispo = req.body.contains('itcs-dispo');
      asked.add(dispo ? 'dispo' : 'operator');
      final calls = dispo
          ? ''
          : call('Merenschwand, Zentrum', '2026-12-13T16:23:54Z') + call('Muri AG, Bahnhof', '2026-12-13T16:35:00Z');
      return http.Response(
        '<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0"><OJPResponse>'
        '<siri:ServiceDelivery><OJPTripInfoDelivery><TripInfoResult>$calls</TripInfoResult></OJPTripInfoDelivery>'
        '</siri:ServiceDelivery></OJPResponse></OJP>',
        200,
        headers: {'content-type': 'application/xml; charset=utf-8'},
      );
    });
    final r = DefaultRepository(
      FakePacks(null),
      await SettingsStore.load(),
      clientFactory: (t, e) => OjpClient(token: t, httpClient: client),
    );
    final live = Departure(
      line: '217',
      mode: TransportMode.bus,
      destination: 'Muri AG, Bahnhof',
      planned: DateTime.utc(2026, 12, 13, 16, 22, 30).toLocal(),
      estimated: DateTime.utc(2026, 12, 13, 16, 27, 18).toLocal(),
      journeyRef: 'ch:1:sjyid:100602:itcs-dispo:75f7',
      operatingDay: '2026-12-13',
      copyRefs: const ['ch:1:sjyid:100602:7c83'],
    );
    final t = await r.trip(live);
    expect(asked, ['dispo', 'operator']);
    expect(t.calls.map((c) => c.stop.name), ['Merenschwand, Zentrum', 'Muri AG, Bahnhof']);
    // The live delay (4:48) carried on to the stops ahead.
    expect(t.calls.last.estimated, DateTime.utc(2026, 12, 13, 16, 39, 48).toLocal());
  });
}
