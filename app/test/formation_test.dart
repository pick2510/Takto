import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:takto/data/formation.dart';
import 'package:takto/data/pack_manager.dart';
import 'package:takto/data/repository.dart';
import 'package:takto/data/settings_store.dart';
import 'package:takto/data/store/pack_store_io.dart';
import 'package:takto/models.dart';

void main() {
  // An answer of Takto's server (IC1 from St. Gallen, 15 December 2026), cut to two stops.
  final fixture = File('test/fixtures/formation_ic1.json').readAsStringSync();

  test('reads the server answer: coaches front first, sectors, classes, units and destinations', () {
    final f = Formation.fromJson((jsonDecode(fixture) as Map).cast<String, Object?>());
    expect(f.status, FormationStatus.available);
    final st = f.at('ch:1:sloid:6302')!;
    expect(st.name, 'St. Gallen');
    expect(st.platform, '1');
    expect(st.coaches.map((c) => c.number), [
      '11',
      '12',
      '13',
      '14',
      '15',
      '16',
      '17',
      '18',
      '8',
      '7',
      '6',
      '5',
      '4',
      '3',
      '2',
      '1',
    ]);
    expect(st.coaches.first.sector, 'A');
    expect(st.coaches.first.firstClass, isTrue);
    expect(st.coaches.first.offers, containsAll({CoachOffer.bicycle, CoachOffer.business, CoachOffer.lowFloor}));
    expect(st.coaches[3].type, CoachType.restaurant);
    // two units: no way through between coach 18 and coach 8
    expect(st.coaches[7].noPassageBehind, isTrue);
    expect(st.coaches[8].noPassageAhead, isTrue);
    expect(st.destinations.single, (name: 'Lausanne', from: 1, to: 16));
    // another stop asked for: its own formation; an unknown one: the first stop with coaches
    expect(f.at(f.stops[1].stopRef), same(f.stops[1]));
    expect(f.at('ch:1:sloid:0'), same(st));
  });

  test('pending formations say from when; unknown types and offers are not errors', () {
    final f = Formation.fromJson({
      'status': 'pending',
      'availableFrom': '2026-12-15T16:07:00Z',
      'stops': [
        {
          'stop': 'x',
          'name': 'X',
          'coaches': [
            {
              'position': 1,
              'type': 'hovercraft',
              'offers': ['teleporter', 'bicycle'],
            },
          ],
        },
      ],
    });
    expect(f.status, FormationStatus.pending);
    expect(f.availableFrom, DateTime.utc(2026, 12, 15, 16, 7).toLocal());
    expect(f.stops.single.coaches.single.type, CoachType.unknown);
    expect(f.stops.single.coaches.single.offers, {CoachOffer.bicycle});
  });

  group('repository', () {
    late List<Uri> asked;
    late int status;

    Future<DefaultRepository> repo({String proxy = 'https://proxy.example/'}) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await SettingsStore.load()
        ..proxy = proxy;
      asked = [];
      status = 200;
      final client = MockClient((req) async {
        asked.add(req.url);
        return http.Response(fixture, status, headers: {'content-type': 'application/json; charset=utf-8'});
      });
      return DefaultRepository(
        PackManager(store: FilePackStore(() async => Directory.systemTemp)),
        settings,
        formationClient: (p) => FormationClient(proxy: p, httpClient: client),
      );
    }

    Departure train({TransportMode mode = TransportMode.train, String? journey = 'ch:1:sjyid:100001:732-001'}) =>
        Departure(
          line: 'IC1',
          mode: mode,
          destination: 'Lausanne',
          planned: DateTime(2026, 12, 15, 8),
          journeyRef: journey,
          operatingDay: '2026-12-15',
        );

    test('asks the proxy once per train within 2 minutes', () async {
      final r = await repo();
      final f = await r.formation(train());
      await r.formation(train());
      expect(f.status, FormationStatus.available);
      expect(asked, [
        Uri.parse('https://proxy.example/formation?journey=ch%3A1%3Asjyid%3A100001%3A732-001&day=2026-12-15'),
      ]);
    });

    test('not for buses, journeys without id, or without the proxy; failures show nothing', () async {
      var r = await repo();
      expect((await r.formation(train(mode: TransportMode.bus))).status, FormationStatus.none);
      expect((await r.formation(train(journey: null))).status, FormationStatus.none);
      expect(asked, isEmpty);
      r = await repo(proxy: '');
      expect((await r.formation(train())).status, FormationStatus.none);
      expect(asked, isEmpty);
      r = await repo();
      status = 502;
      expect((await r.formation(train())).status, FormationStatus.none);
    });
  });
}
