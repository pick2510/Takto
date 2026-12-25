// Renders the main screens to PNG with sample data, at phone resolution.
//
//   flutter test --update-goldens --tags screenshots
//
// Output: test/screenshots/*.png. Uses Roboto and Material Icons from the
// Flutter SDK so text and icons render (tests draw boxes by default).
@Tags(['screenshots'])
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:takto/data/store/pack_store_io.dart';
import 'package:takto/app.dart';
import 'package:takto/data/formation.dart';
import 'package:takto/data/pack_manager.dart';
import 'package:takto/data/repository.dart';
import 'package:takto/data/stop_timetable.dart';
import 'package:takto/ui/adaptive.dart' show CupertinoIcons;
import 'package:takto/ui/pdf_screen.dart';
import 'package:takto/data/settings_store.dart';
import 'package:takto/models.dart';
import 'package:takto/ui/departures_screen.dart';
import 'package:takto/ui/favorites_screen.dart';
import 'package:takto/ui/nearby_screen.dart';
import 'package:takto/ui/search_screen.dart';
import 'package:takto/ui/trip_screen.dart';
import 'package:takto/ui/widgets.dart';
import 'package:takto/l10n/l10n.dart';
import 'package:takto/ui/glass.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;

final now = DateTime(2026, 12, 14, 8, 0, 20);
DateTime at(int h, int m) => DateTime(2026, 12, 14, h, m);

const stauffacher = Stop(ref: 'ch:1:sloid:91381', name: 'Zürich, Stauffacher', lat: 47.3734, lon: 8.5293);
const hb = Stop(ref: 'ch:1:sloid:3000', name: 'Zürich HB', lat: 47.3779, lon: 8.5403);
const bellevue = Stop(ref: 'ch:1:sloid:91377', name: 'Zürich, Bellevue', lat: 47.3667, lon: 8.5450);

const diversion = Situation(
  id: 's1',
  summary: 'Line 2: diversion between Paradeplatz and Bellevue',
  detail: 'Construction work at Bürkliplatz until 20 December. Expect delays of up to 5 minutes.',
);

Departure dep(
  String line,
  TransportMode mode,
  String to,
  DateTime planned, {
  int delay = 0,
  String? quay,
  String? newQuay,
  bool cancelled = false,
  List<Situation> sits = const [],
  List<String> features = const [],
  Occupancy? first,
  Occupancy? second,
}) => Departure(
  line: line,
  mode: mode,
  destination: to,
  planned: planned,
  estimated: planned.add(Duration(minutes: delay, seconds: delay > 0 ? 20 : 0)),
  plannedQuay: quay,
  estimatedQuay: newQuay,
  cancelled: cancelled,
  realtime: true,
  situations: sits,
  operator: '849', // VBZ, as OJP reports it
  features: [for (final c in features) TrainFeature(c, featureTexts[c]!)],
  occupancyFirst: first,
  occupancySecond: second,
);

/// Texts as OJP sends them in English.
const featureTexts = {
  'A__WR': 'Restaurant',
  'A__SN': 'Catering area / vending machines',
  'A__FA': 'Family Coach with play area',
  'A__FZ': 'Family zone without play area',
  'A__RZ': 'Quiet zone in 1st class',
  'A__BZ': 'Business zone in 1st class',
  'A__NF': 'Low-floor access',
  'A___R': 'Seat reservation possible',
  'A__FS': 'Free Internet with the SBB FreeSurf app',
  'A__VR': 'BICYCLES: Reservation required',
  'A__VB': 'BIKES: Limited capacity',
};

final stauffacherDeps = <Departure>[
  dep('8', TransportMode.tram, 'Zürich, Klusplatz', at(8, 1), quay: 'B'),
  dep('2', TransportMode.tram, 'Zürich, Tiefenbrunnen', at(8, 2), delay: 4, quay: 'C', sits: [diversion]),
  dep('14', TransportMode.tram, 'Zürich, Seebach', at(8, 3), quay: 'A'),
  dep('9', TransportMode.tram, 'Zürich, Triemli', at(8, 4), delay: 1, quay: 'D'),
  dep('31', TransportMode.bus, 'Zürich, Hegibachplatz', at(8, 5), quay: 'E'),
  dep('3', TransportMode.tram, 'Zürich, Albisriederplatz', at(8, 6), quay: 'D', newQuay: 'B'),
  dep('17', TransportMode.tram, 'Zürich Wiedikon, Bahnhof', at(8, 7), cancelled: true, quay: 'A'),
  dep('8', TransportMode.tram, 'Zürich, Hardturm', at(8, 9), quay: 'A'),
  dep('2', TransportMode.tram, 'Schlieren, Geissweid', at(8, 10), quay: 'D', sits: [diversion]),
  dep('14', TransportMode.tram, 'Zürich, Triemli', at(8, 11), quay: 'D'),
  dep('9', TransportMode.tram, 'Zürich, Hirzenbach', at(8, 12), delay: 2, quay: 'B'),
  dep('31', TransportMode.bus, 'Schlieren, Zentrum', at(8, 14), quay: 'F'),
  dep('3', TransportMode.tram, 'Zürich, Klusplatz', at(8, 15), quay: 'C'),
]..sort((a, b) => a.effective.compareTo(b.effective)); // as the API delivers them

Departure arr(String line, TransportMode mode, String from, DateTime planned, {int? delay, String? quay}) => Departure(
  line: line,
  mode: mode,
  destination: 'Zürich HB',
  origin: from,
  arrival: true,
  planned: planned,
  estimated: delay == null ? null : planned.add(Duration(minutes: delay)),
  plannedQuay: quay,
  realtime: true,
  operator: '11',
);

final hbArrivals = [
  arr('IC5', TransportMode.train, 'Genève-Aéroport', at(8, 0), delay: 0, quay: '14'),
  arr('S12', TransportMode.suburban, 'Brugg AG', at(8, 2), delay: 1, quay: '43/44'),
  arr('RE48', TransportMode.train, 'Schaffhausen', at(8, 5), delay: 6, quay: '10'),
  arr('IR36', TransportMode.train, 'Basel SBB', at(8, 12), delay: 0, quay: '16'),
  arr('S25', TransportMode.suburban, 'Linthal', at(8, 18), quay: '8'),
];

final hbDeps = [
  dep('S6', TransportMode.suburban, 'Uetikon', at(8, 3), quay: '41', features: ['A__NF'], first: .low, second: .low),
  dep(
    'IC5',
    TransportMode.train,
    'Rorschach',
    at(8, 4),
    delay: 3,
    quay: '14',
    features: ['A__WR', 'A__FS', 'A___R', 'A__BZ', 'A__FZ', 'A__RZ'],
    first: .low,
    second: .medium,
  ),
  dep(
    'IC8',
    TransportMode.train,
    'Brig',
    at(8, 6),
    quay: '18',
    features: ['A__FS', 'A__BZ', 'A__FA', 'A__RZ', 'A__NF', 'A___R', 'A__WR', 'A__VR'],
    first: .low,
    second: .high,
  ),
  dep('S11', TransportMode.suburban, 'Seuzach', at(8, 8), quay: '33', features: ['A__NF'], second: .medium),
  dep(
    'IR35',
    TransportMode.train,
    'Chur',
    at(8, 9),
    quay: '10',
    features: ['A__FS', 'A___R', 'A__SN', 'A__NF', 'A__FZ', 'A__VB'],
    first: .low,
    second: .low,
  ),
];

final bellevueDeps = [
  dep('4', TransportMode.tram, 'Zürich, Tiefenbrunnen', at(8, 2)),
  dep('11', TransportMode.tram, 'Zürich, Rehalp', at(8, 4), delay: 1),
  dep('15', TransportMode.tram, 'Zürich, Bucheggplatz', at(8, 6)),
];

/// IC8 at Zürich HB, platform 18: two units, sector A in front (the train leaves towards A).
const ic8Formation = Formation(
  status: FormationStatus.available,
  stops: [
    FormationStop(
      stopRef: 'ch:1:sloid:3000',
      name: 'Zürich HB',
      platform: '18',
      coaches: [
        Coach(position: 0, sector: 'A', type: CoachType.locomotive, noPassageAhead: true),
        Coach(
          position: 1,
          sector: 'A',
          number: '1',
          type: CoachType.coach,
          classes: [1],
          offers: {CoachOffer.business},
        ),
        Coach(position: 2, sector: 'A', number: '2', type: CoachType.coach, classes: [1]),
        Coach(position: 3, sector: 'B', number: '3', type: CoachType.restaurant),
        Coach(position: 4, sector: 'B', number: '4', type: CoachType.family, classes: [2]),
        Coach(
          position: 5,
          sector: 'C',
          number: '5',
          type: CoachType.coach,
          classes: [2],
          offers: {CoachOffer.wheelchair, CoachOffer.stroller},
        ),
        Coach(
          position: 6,
          sector: 'C',
          number: '6',
          type: CoachType.coach,
          classes: [2],
          offers: {CoachOffer.bicycleReservation},
          noPassageBehind: true,
        ),
        Coach(position: 7, sector: 'D', number: '21', type: CoachType.coach, classes: [1, 2], noPassageAhead: true),
        Coach(position: 8, sector: 'D', number: '22', type: CoachType.coach, classes: [2], closed: true),
      ],
    ),
  ],
);

/// Shows a page made earlier: the real renderers are native code.
class FakePdfSystem extends PdfSystem {
  (Uint8List, String)? shared;

  @override
  Future<ui.Image> render(Uint8List pdf) async {
    final codec = await ui.instantiateImageCodec(File('test/fixtures/timetable_page.png').readAsBytesSync());
    return (await codec.getNextFrame()).image;
  }

  @override
  Future<void> share(Uint8List pdf, String name, Rect? from) async => shared = (pdf, name);
}

/// PostAuto 217 becomes the 200 in Affoltern, passengers stay seated: the real trips 21717 and 19938.
const muri = Stop(ref: 'pMuri AG, Bahnhof', name: 'Muri AG, Bahnhof');
final bus217 = Departure(
  line: '217',
  mode: TransportMode.bus,
  operator: '801',
  destination: 'Affoltern a.A., Bahnhof',
  planned: at(8, 2),
  journeyRef: 'j217',
);
final bus200 = Departure(
  line: '200',
  mode: TransportMode.bus,
  operator: '801',
  destination: 'Zürich Enge, Bahnhof/Bederstr.',
  planned: at(8, 44),
  journeyRef: 'j200',
);
const postAuto = {
  '217': [
    ('Muri AG, Bahnhof', 0),
    ('Muri AG, Kreisel', 1),
    ('Muri AG, Egg', 2),
    ('Muri AG, Grindelstrasse', 3),
    ('Aristau, Birri', 5),
    ('Merenschwand, Unterrüti', 7),
    ('Merenschwand, Hinterdorf', 8),
    ('Merenschwand, Zentrum', 15),
    ('Merenschwand, Unterdorf', 15),
    ('Merenschwand, Allmend Gut', 16),
    ('Rickenbach AG, Zürichstrasse', 17),
    ('Obfelden, Unterlunnern', 20),
    ('Obfelden, Gessnerstrasse', 21),
    ('Obfelden, alte Post', 22),
    ('Obfelden, Bachstrasse', 23),
    ('Obfelden, Toussen', 24),
    ('Obfelden, Hölibachstrasse', 25),
    ('Affoltern a.A., Moosbach', 27),
    ('Affoltern a.A., Bahnhof', 30),
  ],
  '200': [
    ('Affoltern a.A., Bahnhof', 0),
    ('Affoltern a.A., Kronenplatz', 1),
    ('Affoltern a.A., Blitzgbach', 3),
    ('Hedingen, Hausacker', 5),
    ('Hedingen, Güpf', 6),
    ('Bonstetten, Dorfstrasse', 9),
    ('Bonstetten-Wettswil, Bahnhof', 12),
    ('Wettswil a.A., Grund', 13),
    ('Wettswil a.A., Moosstrasse', 14),
    ('Wettswil a.A., Industrie', 15),
    ('Zürich, Sihlcity', 24),
    ('Zürich, Sihlcity Nord', 26),
    ('Zürich Enge, Bahnhof/Bederstr.', 30),
  ],
};

class FakeRepository implements TransitRepository {
  /// The start of the last departures request (null: now).
  DateTime? lastFrom;
  int departureCalls = 0;
  bool lastArrivals = false;

  /// Holds back the arrivals until completed.
  Completer<void>? arrivalsGate;

  /// Calls that skipped the cache.
  int refreshes = 0;

  @override
  Future<List<Stop>> around(Stop stop, {double radius = 400}) async => const [];

  @override
  bool get hasOfflineData => true;

  @override
  Future<DepartureBoard> departures(
    Stop stop, {
    DateTime? from,
    Duration window = const Duration(hours: 2),
    bool refresh = false,
    bool arrivals = false,
  }) async {
    lastArrivals = arrivals;
    if (arrivals) await arrivalsGate?.future;
    lastFrom = from;
    departureCalls++;
    if (refresh) refreshes++;
    // A later day (picked date) gets the same timetable, moved to that day.
    final days = from == null ? 0 : DateTime(from.year, from.month, from.day).difference(DateTime(2026, 12, 14)).inDays;
    Departure moved(Departure d) => days == 0
        ? d
        : Departure(
            line: d.line,
            mode: d.mode,
            destination: d.destination,
            planned: d.planned.add(Duration(days: days)),
            estimated: d.estimated?.add(Duration(days: days)),
            plannedQuay: d.plannedQuay,
            estimatedQuay: d.estimatedQuay,
            cancelled: d.cancelled,
            realtime: d.realtime,
            situations: d.situations,
            operator: d.operator,
          );
    final deps = [
      for (final d in switch (stop.ref) {
        'ch:1:sloid:3000' => arrivals ? hbArrivals : hbDeps,
        'ch:1:sloid:91377' => bellevueDeps,
        _ => stauffacherDeps,
      })
        if (from == null || !moved(d).effective.isBefore(from)) moved(d),
    ];
    return DepartureBoard(
      stop: stop,
      departures: deps,
      source: DataSource.live,
      situations: stop == stauffacher
          ? const [Situation(id: 's2', summary: 'Stop C: ticket machine out of order')]
          : const [],
    );
  }

  @override
  Future<Formation> formation(Departure d) async => d.line == 'IC8' ? ic8Formation : Formation.none;

  @override
  Future<TripDetails> trip(Departure d, {Stop? at}) async {
    if (postAuto[d.line] case final stops?) {
      return TripDetails(
        source: DataSource.live,
        calls: [
          for (final (i, (n, m)) in stops.indexed)
            TripCall(
              stop: Stop(ref: 'p$n', name: n),
              plannedDeparture: i == stops.length - 1 ? null : d.planned.add(Duration(minutes: m)),
              plannedArrival: i == 0 ? null : d.planned.add(Duration(minutes: m)),
              estimatedArrival: i == 0 ? null : d.planned.add(Duration(minutes: m + 1)),
            ),
        ],
        continuesAs: [if (d.line == '217') bus200],
      );
    }
    if (d.mode == TransportMode.train) {
      const stops = [
        ('Zürich HB', 0, '18'),
        ('Bern', 56, '7'),
        ('Thun', 76, '1'),
        ('Spiez', 86, '2'),
        ('Brig', 121, '3'),
      ];
      return TripDetails(
        source: DataSource.live,
        calls: [
          for (final (i, (n, m, q)) in stops.indexed)
            TripCall(
              stop: Stop(ref: 't$i', name: n),
              plannedDeparture: i == stops.length - 1 ? null : d.planned.add(Duration(minutes: m)),
              plannedArrival: i == 0 ? null : d.planned.add(Duration(minutes: m - 2)),
              quay: q,
            ),
        ],
      );
    }
    const names = [
      ('Zürich, Farbhof', 0),
      ('Zürich, Letzigrund', 3),
      ('Zürich, Lochergut', 6),
      ('Zürich, Stauffacher', 8),
      ('Zürich, Sihlstrasse', 10),
      ('Zürich, Paradeplatz', 12),
      ('Zürich, Bürkliplatz', 14),
      ('Zürich, Bellevue', 16),
      ('Zürich, Kreuzstrasse', 19),
      ('Zürich, Feldeggstrasse', 20),
      ('Zürich, Tiefenbrunnen', 23),
    ];
    final base = DateTime(2026, 12, 14, 7, 54); // at(7, 54); [at] is the parameter here
    return TripDetails(
      source: DataSource.live,
      situations: [diversion],
      calls: [
        for (final (i, (n, m)) in names.indexed)
          TripCall(
            stop: Stop(ref: 'x$i', name: n),
            plannedDeparture: i == names.length - 1 ? null : base.add(Duration(minutes: m)),
            plannedArrival: i == 0 ? null : base.add(Duration(minutes: m)),
            estimatedDeparture: i >= 3 && i < names.length - 1 ? base.add(Duration(minutes: m + 4)) : null,
            estimatedArrival: i >= 3 ? base.add(Duration(minutes: m + 4)) : null,
            quay: i == 3 ? 'C' : null,
          ),
      ],
    );
  }

  /// Lines at the sample stops, by name; the journey (tram 2) leaves the 2 itself out.
  static const _lines = {
    'Zürich, Farbhof': ['2', '78', '80', '89'],
    'Zürich, Letzigrund': ['2'],
    'Zürich, Lochergut': ['2', '3', '32'],
    'Zürich, Stauffacher': ['2', '3', '8', '9', '14', '17', '31'],
    'Zürich, Sihlstrasse': ['2', '9'],
    'Zürich, Paradeplatz': ['2', '6', '7', '8', '9', '10', '11', '13'],
    'Zürich, Bürkliplatz': ['2', '5', '8', '9', '11', '161', '165'],
    'Zürich, Bellevue': ['2', '4', '5', '8', '9', '11', '15', '912'],
    'Zürich, Kreuzstrasse': ['2', '4'],
    'Zürich, Feldeggstrasse': ['2', '4'],
    'Zürich, Tiefenbrunnen': ['2', '4', '912', 'S6', 'S7', 'S16'],
    // Search results for "zürich st".
    'Zürich, Stadelhofen': ['8', '11', '15', '912', '916'],
    'Zürich Stadelhofen, Bahnhof': ['S3', 'S5', 'S6', 'S7', 'S9', 'S11', 'S12', 'S15', 'S16', 'S18', 'S20'],
    'Zürich, Stadtgrenze': ['2', '80'],
    'Zürich, Sternen Oerlikon': ['10', '11', '14', '61', '62', '94'],
    'Zürich, Stockerstrasse': ['66'],
    // Three-digit lines: only two fit in a row.
    'Engelberg, Bahnhof': ['300', '301', '302', '303', '304'],
    'Tiengen (Hochrhein), Bahnhof': ['7340', '7341', '7342', '7345', '7348'],
    // Nearby Stauffacher.
    'Zürich, Bezirksgebäude': ['8'],
    'Zürich, Kaserne': ['2', '3', '31'],
    'Zürich, Helvetiaplatz': ['8', '32'],
    'Zürich, Selnau': ['S4', 'S10'],
  };

  @override
  Future<List<LineDirection>> lineDirections(Stop stop, String line) async => line != '2'
      ? const []
      : [
          for (final (to, next) in [
            ('Zürich, Tiefenbrunnen', 'Zürich, Sihlstrasse'),
            ('Schlieren', 'Zürich, Lochergut'),
          ])
            LineDirection(
              stop: stop,
              line: line,
              feedStart: DateTime(2026, 12, 13),
              feedEnd: DateTime(2027, 2, 28),
              patterns: [
                LinePattern(
                  id: 1,
                  headsign: to,
                  operator: '849',
                  mode: TransportMode.tram,
                  stops: [
                    (stop, 0),
                    (Stop(ref: next, name: next), 120),
                    (Stop(ref: to, name: to), 900),
                  ],
                  trips: [for (var m = 6 * 60; m < 23 * 60; m += 10) (m * 60, Uint8List(12)..fillRange(0, 12, 255))],
                ),
              ],
            ),
        ];

  @override
  Future<Map<String, List<StopLine>>> linesAt(List<Stop> stops) async => {
    for (final s in stops)
      s.ref: [
        for (final l in _lines[s.name] ?? const <String>[])
          StopLine(
            line: l,
            mode: l.startsWith('S')
                ? TransportMode.suburban
                : int.parse(l) < 30
                ? TransportMode.tram
                : TransportMode.bus,
            operator: '849',
          ),
      ]..sort(StopLine.compare),
  };

  @override
  Future<List<Stop>> search(String query) async => [
    if (query == 'bahnhof') ...const [
      Stop(ref: '7', name: 'Engelberg, Bahnhof'),
      Stop(ref: '8', name: 'Tiengen (Hochrhein), Bahnhof'),
      Stop(ref: '9', name: 'Engelberg, Bahnhof'),
    ] else ...const [
      Stop(ref: '1', name: 'Zürich, Stauffacher'),
      Stop(ref: '2', name: 'Zürich, Stadelhofen'),
      Stop(ref: '3', name: 'Zürich Stadelhofen, Bahnhof'),
      Stop(ref: '4', name: 'Zürich, Stadtgrenze'),
      Stop(ref: '5', name: 'Zürich, Sternen Oerlikon'),
      Stop(ref: '6', name: 'Zürich, Stockerstrasse'),
    ],
  ];

  @override
  Future<List<Stop>> nearby(double lat, double lon, {double radius = 500}) async => const [
    Stop(ref: 'ch:1:sloid:91381', name: 'Zürich, Stauffacher', distance: 64),
    Stop(ref: 'a', name: 'Zürich, Sihlstrasse', distance: 287),
    Stop(ref: 'b', name: 'Zürich, Bezirksgebäude', distance: 312),
    Stop(ref: 'c', name: 'Zürich, Kaserne', distance: 356),
    Stop(ref: 'd', name: 'Zürich, Helvetiaplatz', distance: 404),
    Stop(ref: 'e', name: 'Zürich, Selnau', distance: 471),
  ];
}

Future<void> loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT']!;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String name) async => ByteData.sublistView(await File('$dir/$name').readAsBytes());
  await (FontLoader('Roboto')
        ..addFont(f('Roboto-Regular.ttf'))
        ..addFont(f('Roboto-Medium.ttf'))
        ..addFont(f('Roboto-Bold.ttf'))
        ..addFont(f('Roboto-Black.ttf')))
      .load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
  // iPhone screenshots: Roboto stands in for Apple's system font, which tests cannot load.
  for (final family in ['CupertinoSystemText', 'CupertinoSystemDisplay']) {
    await (FontLoader(family)
          ..addFont(f('Roboto-Regular.ttf'))
          ..addFont(f('Roboto-Medium.ttf'))
          ..addFont(f('Roboto-Bold.ttf')))
        .load();
  }
  final icons = Directory('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev')
      .listSync()
      .whereType<Directory>()
      .where((d) => d.path.contains('/cupertino_icons-1.'))
      .map((d) => File('${d.path}/assets/CupertinoIcons.ttf'))
      .where((f) => f.existsSync())
      .firstOrNull;
  if (icons != null) {
    await (FontLoader(
      'packages/cupertino_icons/CupertinoIcons',
    )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

Future<Widget> app(
  Widget home, {
  Brightness brightness = Brightness.light,
  TargetPlatform? platform,
  Locale locale = const Locale('en'),
  FakeRepository? repository,
  Future<(double, double)> Function()? locator,
  PackManager? packs,
  bool packOffered = true,
}) async {
  // The first-start timetable offer is tested on its own.
  SharedPreferences.setMockInitialValues({'packOffered': packOffered});
  final settings = await SettingsStore.load();
  for (final s in [stauffacher, hb, bellevue]) {
    settings.toggleFavorite(s);
  }
  for (final s in [
    stauffacher,
    bellevue,
    hb,
    const Stop(ref: 'r', name: 'Winterthur'),
    const Stop(ref: 'q', name: 'Bern'),
  ]) {
    settings.addRecent(s);
  }
  return AppScope(
    repository: repository ?? FakeRepository(),
    settings: settings,
    packs: packs ?? PackManager(store: FilePackStore(() async => Directory.systemTemp)),
    locator: locator ?? () async => (47.3734, 8.5293),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light, platform: platform),
      darkTheme: buildTheme(Brightness.dark, platform: platform),
      themeMode: brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
      locale: locale,
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) {
        setLocalizations(AppLocalizations.of(context));
        // As in TaktoApp: the glass setting applies live.
        return ListenableBuilder(
          listenable: settings,
          builder: (context, _) => glassAppearance(look: settings.glassLook, child: child!),
        );
      },
      home: home,
    ),
  );
}

void main() {
  setUpAll(() async {
    await loadFonts();
    LineColors.current = LineColors.fromJson(
      jsonDecode(File('assets/line_colors.json').readAsStringSync()) as Map<String, Object?>,
    );
  });

  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget home, {
    Brightness b = Brightness.light,
    TargetPlatform? platform,
    Locale locale = const Locale('en'),
    Offset scroll = Offset.zero,
    double height = 2340,
  }) async {
    tester.view.physicalSize = Size(1080, height);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(await app(home, brightness: b, platform: platform, locale: locale));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    if (scroll != Offset.zero) {
      await tester.drag(find.byType(Scrollable).first, scroll);
      await tester.pumpAndSettle();
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/$name.png'));
  }

  Widget withNav(Widget body, int tab) => Scaffold(
    body: body,
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      destinations: const [
        NavigationDestination(icon: Icon(Icons.star_outline), selectedIcon: Icon(Icons.star), label: 'Favorites'),
        NavigationDestination(icon: Icon(Icons.near_me_outlined), selectedIcon: Icon(Icons.near_me), label: 'Nearby'),
        NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
        NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune), label: 'Settings'),
      ],
    ),
  );

  testWidgets('departures', (t) => shot(t, '01_departures', DeparturesScreen(stop: stauffacher, now: now)));
  testWidgets('favorites', (t) => shot(t, '02_favorites', withNav(FavoritesScreen(now: now), 0)));
  testWidgets(
    'trip',
    (t) =>
        shot(t, '03_trip', TripScreen(departure: stauffacherDeps.firstWhere((d) => d.line == '2'), from: stauffacher)),
  );
  testWidgets('nearby locates again whenever its tab is shown', (t) async {
    var located = 0;
    await t.runAsync(() async {
      await t.pumpWidget(
        await app(
          HomeShell(initialTab: 1, now: now),
          locator: () async {
            located++;
            return (47.3734, 8.5293);
          },
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await t.pumpAndSettle();
    expect(located, 1);
    await t.tap(find.text('Favorites'));
    await t.pumpAndSettle();
    expect(located, 1);
    await t.tap(find.text('Nearby'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await t.pumpAndSettle();
    expect(located, 2);
    expect(find.text('Zürich, Stauffacher'), findsWidgets); // the list stayed and was refreshed
  });

  testWidgets('the live dot only on a journey with a forecast', (t) async {
    Future<Finder> open(Departure d) async {
      await t.runAsync(() async {
        await t.pumpWidget(await app(TripScreen(key: ValueKey(d.line), departure: d, from: stauffacher)));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await t.pumpAndSettle();
      return find.text('Live');
    }

    // The tram has live times; the sample train is loaded online but has none.
    expect(await open(stauffacherDeps.firstWhere((d) => d.line == '2')), findsOneWidget);
    expect(await open(hbDeps.firstWhere((d) => d.line == 'IC8')), findsNothing);
  });
  testWidgets('nearby', (t) => shot(t, '04_nearby', withNav(const NearbyScreen(), 1)));
  testWidgets('search', (t) => shot(t, '05_search', withNav(const SearchScreen(initialQuery: 'zürich st'), 2)));
  testWidgets('settings', (t) => shot(t, '06_settings', const HomeShell(initialTab: 3)));
  testWidgets(
    'departures dark',
    (t) => shot(
      t,
      '07_departures_dark',
      DeparturesScreen(stop: stauffacher, now: now),
      b: Brightness.dark,
    ),
  );

  // The same screens as they look on the iPhone.
  const ios = TargetPlatform.iOS;
  testWidgets(
    'ios departures',
    (t) => shot(
      t,
      'ios_01_departures',
      DeparturesScreen(stop: stauffacher, now: now),
      platform: ios,
    ),
  );
  testWidgets('ios favorites', (t) => shot(t, 'ios_02_favorites', HomeShell(initialTab: 0, now: now), platform: ios));
  testWidgets(
    'ios trip',
    (t) => shot(
      t,
      'ios_03_trip',
      TripScreen(departure: stauffacherDeps.firstWhere((d) => d.line == '2'), from: stauffacher),
      platform: ios,
    ),
  );
  testWidgets(
    'ios trip that goes on as another line, German',
    (t) => shot(
      t,
      'ios_14_continues',
      TripScreen(departure: bus217, from: muri, now: now),
      platform: ios,
      locale: const Locale('de'),
      height: 3050, // the whole journey, with the line below its last stop
    ),
  );
  testWidgets('trip that goes on as another line', (t) async {
    await shot(
      t,
      '14_continues',
      TripScreen(departure: bus217, from: muri, now: now),
      scroll: const Offset(0, -2000),
    );
    // Tapping it opens the next journey, which ends there.
    await t.tap(find.textContaining('Zürich Enge', findRichText: true));
    await t.pumpAndSettle();
    expect(find.text('Hedingen, Güpf'), findsOneWidget);
    expect(find.textContaining('Continues as', findRichText: true), findsNothing);
  });
  for (final platform in [ios, TargetPlatform.android]) {
    testWidgets('timetable as PDF: line, direction, preview, share ($platform)', (t) async {
      final apple = platform == ios;
      final system = FakePdfSystem();
      final real = pdfSystem;
      pdfSystem = system;
      addTearDown(() => pdfSystem = real);
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 2.625;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        await t.pumpWidget(
          await app(
            DeparturesScreen(stop: stauffacher, now: now),
            platform: platform,
            locale: const Locale('de'),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await t.pumpAndSettle();
      expect(find.text('Fahrplan als PDF'), findsNothing); // no line picked yet
      await t.tap(find.widgetWithText(LineBadge, '2').first);
      await t.pumpAndSettle();
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('screenshots/${apple ? 'ios_' : ''}15_pdf.png'));
      await t.tap(find.text('Fahrplan als PDF'));
      // The spinner turns while the sheet is open: no pumpAndSettle.
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screenshots/${apple ? 'ios_' : ''}15_pdf_direction.png'),
      );
      await t.runAsync(() async {
        await t.tap(find.text('Richtung Schlieren'));
        for (var i = 0; i < 50 && find.byType(RawImage).evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
      });
      await t.pump(const Duration(seconds: 1));
      expect(system.shared, isNull); // shown first, nothing handed over yet
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('screenshots/${apple ? 'ios_' : ''}15_pdf_preview.png'),
      );
      // iOS prints from the share sheet.
      expect(find.byIcon(apple ? CupertinoIcons.printer : Icons.print_outlined), apple ? findsNothing : findsOneWidget);
      await t.tap(find.byIcon(apple ? CupertinoIcons.share : Icons.share));
      await t.pump();
      expect(system.shared!.$2, 'Zürich, Stauffacher - 2 - Schlieren.pdf');
      expect(String.fromCharCodes(system.shared!.$1.take(5)), '%PDF-');
    });
  }
  testWidgets(
    'ios station: occupancy and train features',
    (t) => shot(
      t,
      'ios_11_station',
      DeparturesScreen(stop: hb, now: now),
      platform: ios,
    ),
  );
  testWidgets(
    'ios train journey: on board',
    (t) => shot(
      t,
      'ios_12_train_trip',
      TripScreen(departure: hbDeps.firstWhere((d) => d.line == 'IC8'), from: hb, now: now),
      platform: ios,
    ),
  );
  for (final (name, platform, lang) in [
    ('13_arrivals', TargetPlatform.android, 'en'),
    ('ios_13_arrivals', ios, 'de'),
  ]) {
    testWidgets(
      'arrivals: $name',
      (t) => shot(
        t,
        name,
        DeparturesScreen(stop: hb, now: now, arrivals: true),
        platform: platform,
        locale: Locale(lang),
      ),
    );
  }
  testWidgets('arrivals and departures: never one under the other', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final repo = FakeRepository()..arrivalsGate = Completer<void>();
    await tester.pumpWidget(
      (await tester.runAsync(
        () => app(
          DeparturesScreen(stop: hb, now: now),
          repository: repo,
        ),
      ))!,
    );
    await tester.pumpAndSettle();
    final departures = tester.widgetList(find.byType(DepartureTile)).length;

    await tester.tap(find.text('Arrivals'));
    await tester.pump();
    expect(repo.lastArrivals, isTrue);
    expect(find.byType(DepartureTile), findsNothing, reason: 'departures gone while the arrivals load');

    // Back before they are here: the late arrivals must not replace the departures.
    await tester.tap(find.text('Departures'));
    await tester.pumpAndSettle();
    repo.arrivalsGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(DepartureTile), findsNWidgets(departures));
    expect(find.text('from Basel SBB'), findsNothing);

    await tester.tap(find.text('Arrivals'));
    await tester.pumpAndSettle();
    expect(find.text('from Basel SBB'), findsOneWidget);
  });
  testWidgets(
    'station dark',
    (t) => shot(
      t,
      '08_station_dark',
      DeparturesScreen(stop: hb, now: now),
      b: Brightness.dark,
    ),
  );
  testWidgets(
    'ios search',
    (t) => shot(t, 'ios_05_search', const SearchScreen(initialQuery: 'zürich st'), platform: ios),
  );
  for (final scale in [1.0, 1.6]) {
    testWidgets('line badges stay within their stop, text size $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await shot(
        tester,
        'ios_05_search_bus_${scale == 1 ? 'normal' : 'large'}',
        const SearchScreen(initialQuery: 'bahnhof'),
        platform: ios,
      );
      final tiles = find.byType(StopTile);
      expect(tiles, findsNWidgets(3));
      for (final tile in tiles.evaluate()) {
        final box = tester.getRect(find.byWidget(tile.widget));
        final badges = find.descendant(of: find.byWidget(tile.widget), matching: find.byType(LineBadge));
        expect(badges, findsWidgets);
        for (final b in badges.evaluate()) {
          final r = tester.getRect(find.byWidget(b.widget));
          expect(r.top >= box.top && r.bottom <= box.bottom, isTrue, reason: '$r in $box');
        }
      }
    });
  }
  testWidgets('ios settings', (t) => shot(t, 'ios_06_settings', const HomeShell(initialTab: 3), platform: ios));
  // Scrolled: the list runs on under the bar and frosts there (iOS scroll edge effect). Tests get the
  // package's uniform-blur fallback (no compiled shader), so the frost ends in a line the iPhone does not show.
  testWidgets(
    'ios departures scrolled',
    (t) => shot(
      t,
      'ios_10_departures_scrolled',
      DeparturesScreen(stop: stauffacher, now: now),
      platform: ios,
      scroll: const Offset(0, -260),
    ),
  );
  testWidgets(
    'ios settings dark',
    (t) => shot(t, 'ios_07_settings_dark', const HomeShell(initialTab: 3), platform: ios, b: Brightness.dark),
  );

  // The national languages: departures and settings in German, French and Italian.
  for (final lang in ['de', 'fr', 'it']) {
    testWidgets(
      '$lang departures',
      (t) => shot(
        t,
        '${lang}_01_departures',
        DeparturesScreen(stop: stauffacher, now: now),
        platform: ios,
        locale: Locale(lang),
      ),
    );
    testWidgets(
      '$lang settings',
      (t) => shot(t, '${lang}_06_settings', const HomeShell(initialTab: 3), platform: ios, locale: Locale(lang)),
    );
  }

  // A stop further on in the journey: its departures after you arrive there.
  final line2 = stauffacherDeps.firstWhere((d) => d.line == '2');
  testWidgets(
    'after arrival',
    (t) => shot(
      t,
      'ios_08_after_arrival',
      DeparturesScreen(stop: stauffacher, now: now, after: at(8, 7)),
      platform: ios,
    ),
  );

  Future<FakeRepository> openTrip(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final repo = FakeRepository();
    await tester.runAsync(() async {
      await tester.pumpWidget(
        await app(
          TripScreen(departure: line2, from: stauffacher, now: now),
          repository: repo,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('a later stop opens with the departures after the arrival there', (tester) async {
    final repo = await openTrip(tester);
    await tester.tap(find.text('Zürich, Bellevue'));
    await tester.pumpAndSettle();
    // Bellevue: planned 08:10, live 4 minutes late.
    expect(repo.lastFrom, at(8, 14));
    expect(find.text('After your arrival at 08:14'), findsOneWidget);

    await tester.tap(find.text('From now'));
    await tester.pumpAndSettle();
    expect(repo.lastFrom, now.subtract(const Duration(minutes: 1)));
    expect(find.textContaining('After your arrival'), findsNothing);
  });

  testWidgets('a stop already passed opens with the departures from now', (tester) async {
    final repo = await openTrip(tester);
    await tester.tap(find.text('Zürich, Letzigrund'));
    await tester.pumpAndSettle();
    expect(repo.lastFrom, now.subtract(const Duration(minutes: 1)));
    expect(find.textContaining('After your arrival'), findsNothing);
  });

  for (final (name, platform) in [('iPhone', ios), ('Android', TargetPlatform.android)]) {
    testWidgets('$name: Cancel leaves the search for the tab before it', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(await app(const HomeShell(initialTab: 1), platform: platform));
      });
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search').last);
      await tester.pumpAndSettle();
      // The keyboard is up and covers the tab bar: Cancel is the way out.
      await tester.enterText(find.byType(EditableText), 'zür');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsNothing);
      // Back on Nearby, where the user came from; the search is empty again.
      expect(find.text('Nearby').evaluate().length, greaterThan(1));
      expect(tester.widget<EditableText>(find.byType(EditableText, skipOffstage: false)).controller.text, '');
    });
  }

  testWidgets('iPhone: the glass setting switches live', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(await app(const HomeShell(initialTab: 3), platform: ios));
    });
    await tester.pumpAndSettle();
    lg.GlassAccessibilityScope scope() => tester.widget(find.byType(lg.GlassAccessibilityScope).first);
    expect(scope().reduceTransparency, isNull); // clear: follows the system
    await tester.tap(find.text('Frosted'));
    await tester.pumpAndSettle();
    expect(scope().reduceTransparency, isTrue);
    await tester.tap(find.text('Tinted'));
    await tester.pumpAndSettle();
    expect(scope().reduceTransparency, isNull);
    expect(find.byType(lg.GlassTheme), findsWidgets);
  });

  testWidgets(
    'departures at a chosen time',
    (t) => shot(
      t,
      'ios_09_departures_at',
      DeparturesScreen(stop: stauffacher, now: now, at: DateTime(2026, 12, 15, 8, 3)),
      platform: ios,
    ),
  );

  for (final (name, platform) in [('iPhone', ios), ('Android', TargetPlatform.android)]) {
    testWidgets('$name: pick a date and time, then back to now', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final repo = FakeRepository();
      await tester.runAsync(() async {
        await tester.pumpWidget(
          await app(
            DeparturesScreen(stop: stauffacher, now: now),
            platform: platform,
            repository: repo,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(repo.lastFrom, now.subtract(const Duration(minutes: 1)));

      final button = platform == ios ? find.bySemanticsLabel('Date and time') : find.byTooltip('Date and time');
      await tester.tap(button.first);
      await tester.pumpAndSettle();
      if (platform == ios) {
        await tester.tap(find.text('Done'));
      } else {
        await tester.tap(find.text('OK')); // the day
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK')); // the time
      }
      await tester.pumpAndSettle();
      // The picker starts at now: departures from 08:00, clock times, a way back.
      expect(repo.lastFrom, DateTime(2026, 12, 14, 8, 0));
      expect(find.text('Departures from 08:00'), findsOneWidget);

      await tester.tap(find.text('From now'));
      await tester.pumpAndSettle();
      expect(repo.lastFrom, now.subtract(const Duration(minutes: 1)));
      expect(find.textContaining('Departures from'), findsNothing);
    });
  }

  testWidgets('tapping a time switches minutes and clock times; the rest of the row opens the journey', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        await app(
          DeparturesScreen(stop: stauffacher, now: now),
          platform: ios,
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
    expect(find.text("1'"), findsOneWidget);
    await tester.tap(find.text("1'"));
    await tester.pumpAndSettle();
    expect(find.text("1'"), findsNothing);
    expect(find.text('08:01'), findsOneWidget);
    await tester.tap(find.text('08:01'));
    await tester.pumpAndSettle();
    expect(find.text("1'"), findsOneWidget);
    // The destination still opens the journey.
    await tester.tap(find.text('Zürich, Klusplatz'));
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsOneWidget);
  });

  for (final scale in [1.0, 1.4]) {
    testWidgets('journey: each dot sits on the middle of its stop name (text size $scale)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final line2 = stauffacherDeps.firstWhere((d) => d.line == '2');
      await tester.runAsync(() async {
        await tester.pumpWidget(
          await app(
            TripScreen(departure: line2, from: stauffacher, now: now),
            platform: ios,
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      bool isDot(Widget w) =>
          w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).shape == BoxShape.circle;
      // Each stop is one InkWell row: its dot and its name (the first Text right of the dot).
      final rows = find.descendant(of: find.byType(TripScreen), matching: find.byType(InkWell));
      var checked = 0;
      for (final row in rows.evaluate()) {
        final dot = find.descendant(of: find.byWidget(row.widget), matching: find.byWidgetPredicate(isDot));
        if (dot.evaluate().isEmpty) continue;
        final c = tester.getCenter(dot.first);
        final name = find
            .descendant(of: find.byWidget(row.widget), matching: find.byType(RichText))
            .evaluate()
            .map((e) => e.renderObject! as RenderParagraph)
            .firstWhere((p) => p.localToGlobal(Offset.zero).dx > c.dx);
        // Names next to many connecting lines can wrap: the dot belongs on the middle of the first line.
        final firstLine = name.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: 1)).first;
        final middle = name.localToGlobal(Offset.zero).dy + (firstLine.top + firstLine.bottom) / 2;
        expect((c.dy - middle).abs(), lessThan(1.5), reason: 'dot at ${c.dy}, first line at $middle');
        checked++;
      }
      expect(checked, greaterThan(2));
    });
  }

  group('first start offers the timetable once', () {
    late int packRequests;
    PackManager packs() {
      packRequests = 0;
      final client = MockClient((req) async {
        if (req.url.path.endsWith('manifest.json')) {
          return http.Response(
            jsonEncode({
              'created': '2026-12-15T18:45:36Z',
              'packs': [
                {
                  'id': 'ch',
                  'name': 'Schweiz',
                  'url': 'switzerland.sqlite.gz',
                  'size': 32070563,
                  'sha256': '0',
                  'feed_start': '20261213',
                  'feed_end': '20271211',
                },
              ],
            }),
            200,
          );
        }
        packRequests++;
        return http.Response('', 404);
      });
      final dir = Directory.systemTemp.createTempSync('offer');
      addTearDown(() => dir.deleteSync(recursive: true));
      return PackManager(
        client: client,
        store: FilePackStore(() async => dir),
        manifestUrl: 'https://x.org/manifest.json',
      );
    }

    Future<SettingsStore> start(WidgetTester tester, PackManager p) async {
      final shell = (await tester.runAsync(() => app(const HomeShell(initialTab: 3), packs: p, packOffered: false)))!;
      await tester.pumpWidget(shell);
      await tester.pumpAndSettle();
      return AppScope.of(tester.element(find.byType(HomeShell))).settings;
    }

    testWidgets('later', (tester) async {
      final settings = await start(tester, packs());
      expect(find.text('Download the timetable?'), findsOneWidget);
      expect(find.text('Download (32 MB)'), findsWidgets);
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.text('Download the timetable?'), findsNothing);
      expect(settings.packOffered, isTrue);
      expect(packRequests, 0);
    });

    testWidgets('download, on any connection', (tester) async {
      await start(tester, packs());
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Download (32 MB)')));
      await tester.pumpAndSettle();
      expect(packRequests, 1);
    });
  });

  testWidgets('a board from now is fetched afresh when opened and when back from a journey', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final repo = FakeRepository();
    // The real clock: only a board from now refreshes.
    final board = (await tester.runAsync(() => app(DeparturesScreen(stop: hb), repository: repo)))!;
    await tester.pumpWidget(board);
    await tester.pumpAndSettle();
    expect(repo.refreshes, 1);

    await tester.tap(find.byType(DepartureTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsOneWidget);
    expect(repo.refreshes, 1, reason: 'nothing fetched for the board while the journey is open');
    Navigator.of(tester.element(find.byType(TripScreen))).pop();
    await tester.pumpAndSettle();
    expect(repo.refreshes, 2);

    // From a picked time: the cache is fine.
    final picked = (await tester.runAsync(
      () => app(
        DeparturesScreen(stop: hb, at: DateTime(2026, 12, 14, 9)),
        repository: repo,
      ),
    ))!;
    await tester.pumpWidget(picked);
    await tester.pumpAndSettle();
    expect(repo.refreshes, 2);
    await tester.pumpWidget(const SizedBox()); // stops the board's timers
  });

  testWidgets('favourites: previews refresh every 30 s while visible, and on coming back', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed); // as in the running app
    final repo = FakeRepository();
    // Built outside runAsync, so the screen's timers run on the test's fake clock.
    final shell = (await tester.runAsync(() => app(const HomeShell(initialTab: 0), repository: repo)))!;
    await tester.pumpWidget(shell);
    await tester.pump();
    final first = repo.departureCalls;
    expect(first, greaterThan(0));

    await tester.pump(const Duration(seconds: 16));
    expect(repo.departureCalls, first, reason: 'not yet after 15 s');
    await tester.pump(const Duration(seconds: 15));
    await tester.pump();
    final second = repo.departureCalls;
    expect(second, greaterThan(first), reason: 'fetched again after 30 s');

    // Another tab: nothing is fetched in the background.
    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 60));
    expect(repo.departureCalls, second);

    // Back on Favorites: the stale previews are fetched straight away.
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(repo.departureCalls, greaterThan(second));
  });

  for (final (name, scale) in [('ios_de_06_settings_text_large', 1.35), ('de_06_settings', 1.0)]) {
    testWidgets('iPhone, German, system text size $scale: the tab bar labels keep clear of its edge', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await shot(tester, name, const HomeShell(initialTab: 3), platform: ios, locale: const Locale('de'));
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(GlassTabBar));
      for (final label in ['Favoriten', 'In der Nähe', 'Suche', 'Einstellungen']) {
        final r = tester.getRect(find.text(label).last);
        expect(r.left - bar.left, greaterThanOrEqualTo(28), reason: '$label: ${r.left - bar.left} from the left edge');
        expect(
          bar.right - r.right,
          greaterThanOrEqualTo(28),
          reason: '$label: ${bar.right - r.right} from the right edge',
        );
      }
    });
  }
}
