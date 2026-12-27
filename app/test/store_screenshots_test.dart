// App Store screenshots: iPhone 6.9" (1320 × 2868 px) and iPad 13" (2752 × 2064 px), in the four languages, from the sample data of
// screenshots_test.dart. Skipped in normal test runs (dart_test.yaml); to render them:
//
//   flutter test test/store_screenshots_test.dart --run-skipped --update-goldens
//
// Output: store/screenshots/<language>/*.png, for the iPad in ipad/ there. Roboto stands in for Apple's system font, which tests
// cannot load.
@Tags(['store'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takto/app.dart';
import 'package:takto/data/stop_timetable.dart';
import 'package:takto/models.dart';
import 'package:takto/ui/departures_screen.dart';
import 'package:takto/ui/favorites_screen.dart';
import 'package:takto/ui/pdf_screen.dart';
import 'package:takto/ui/split_view.dart';
import 'package:takto/ui/widgets.dart' show LineColors;
import 'package:takto/ui/search_screen.dart';
import 'package:takto/ui/trip_screen.dart';

import 'screenshots_test.dart' as s;

/// OJP's own texts for these features, as it sends them in each language (Zürich HB, 14 Dec 2026).
const _features = {
  'de': {
    'A__WR': 'Restaurant',
    'A__FA': 'Familienwagen mit Spielplatz',
    'A__FZ': 'Familienzone ohne Spielplatz',
    'A__RZ': 'Ruhezone in 1. Klasse',
    'A__BZ': 'Businesszone in 1. Klasse',
    'A__NF': 'Niederflureinstieg',
    'A___R': 'Platzreservierung möglich',
    'A__FS': 'Gratis-Internet mit der App SBB FreeSurf',
    'A__VR': 'VELOS: Reservierung obligatorisch',
  },
  'fr': {
    'A__WR': 'Restaurant',
    'A__FA': 'Voiture-familles avec aire de jeux',
    'A__FZ': 'Espace familles sans aire de jeux',
    'A__RZ': 'Espace silence en 1re classe',
    'A__BZ': 'Espace affaires en 1re classe',
    'A__NF': 'Accès à plancher surbaissé',
    'A___R': 'Réservation de place possible',
    'A__FS': "Connexion Internet gratuite avec l'app FreeSurf CFF",
    'A__VR': 'VELOS: Réservation obligatoire',
  },
  'it': {
    'A__WR': 'Ristorante',
    'A__FA': 'Carrozza famiglia con compartimento giochi',
    'A__FZ': 'Zona famiglia senza compartimento giochi',
    'A__RZ': 'Zona silenzio in 1ª classe',
    'A__BZ': 'Zona business in 1ª classe',
    'A__NF': 'Accesso a pianale ribassato',
    'A___R': 'Prenotazione del posto possibile',
    'A__FS': "Connessione Internet gratuita con l'app FreeSurf FFS",
    'A__VR': 'BICICLETTE: prenotazione obbligatoria',
  },
};

/// The sample alerts, as an operator would write them in each language.
const _alerts = {
  'de': {
    'Line 2: diversion between Paradeplatz and Bellevue': 'Linie 2: Umleitung zwischen Paradeplatz und Bellevue',
    'Construction work at Bürkliplatz until 20 December. Expect delays of up to 5 minutes.':
        'Bauarbeiten am Bürkliplatz bis 20. Dezember. Mit Verspätungen bis 5 Minuten ist zu rechnen.',
    'Stop C: ticket machine out of order': 'Kante C: Billettautomat ausser Betrieb',
  },
  'fr': {
    'Line 2: diversion between Paradeplatz and Bellevue': 'Ligne 2 : déviation entre Paradeplatz et Bellevue',
    'Construction work at Bürkliplatz until 20 December. Expect delays of up to 5 minutes.':
        'Travaux à Bürkliplatz jusqu’au 20 décembre. Retards possibles jusqu’à 5 minutes.',
    'Stop C: ticket machine out of order': 'Quai C : distributeur de billets hors service',
  },
  'it': {
    'Line 2: diversion between Paradeplatz and Bellevue': 'Linea 2: deviazione tra Paradeplatz e Bellevue',
    'Construction work at Bürkliplatz until 20 December. Expect delays of up to 5 minutes.':
        'Lavori a Bürkliplatz fino al 20 dicembre. Possibili ritardi fino a 5 minuti.',
    'Stop C: ticket machine out of order': 'Fermata C: distributore di biglietti fuori servizio',
  },
};

/// The sample data with its texts in [lang].
class StoreRepository extends s.FakeRepository {
  StoreRepository(this.lang);

  final String lang;

  String _alert(String text) => _alerts[lang]?[text] ?? text;

  Situation _situation(Situation x) =>
      Situation(id: x.id, summary: _alert(x.summary), detail: x.detail == null ? null : _alert(x.detail!));

  /// [d] with its texts in [lang].
  Departure localized(Departure d) => Departure(
    line: d.line,
    mode: d.mode,
    destination: d.destination,
    planned: d.planned,
    estimated: d.estimated,
    plannedQuay: d.plannedQuay,
    estimatedQuay: d.estimatedQuay,
    cancelled: d.cancelled,
    realtime: d.realtime,
    situations: [for (final x in d.situations) _situation(x)],
    operator: d.operator,
    features: [for (final f in d.features) TrainFeature(f.code, _features[lang]?[f.code] ?? f.text)],
    occupancyFirst: d.occupancyFirst,
    occupancySecond: d.occupancySecond,
    origin: d.origin,
    arrival: d.arrival,
  );

  @override
  Future<DepartureBoard> departures(
    Stop stop, {
    DateTime? from,
    Duration window = const Duration(hours: 2),
    bool refresh = false,
    bool arrivals = false,
  }) async {
    final b = await super.departures(stop, from: from, window: window, refresh: refresh, arrivals: arrivals);
    return DepartureBoard(
      stop: b.stop,
      departures: [for (final d in b.departures) localized(d)],
      source: b.source,
      situations: [for (final x in b.situations) _situation(x)],
    );
  }

  @override
  Future<TripDetails> trip(Departure d, {Stop? at}) async {
    final t = await super.trip(d, at: at);
    return TripDetails(
      calls: t.calls,
      source: t.source,
      situations: [for (final x in t.situations) _situation(x)],
      continuesAs: t.continuesAs,
    );
  }
}

/// Shows line 5's real timetable in [lang], drawn beforehand: the renderers are native code.
class _StorePdf extends PdfSystem {
  const _StorePdf(this.lang);

  final String lang;

  @override
  Future<ui.Image> render(Uint8List pdf) async {
    final codec = await ui.instantiateImageCodec(File('test/fixtures/store_timetable_$lang.png').readAsBytesSync());
    return (await codec.getNextFrame()).image;
  }
}

/// Opens [page] on top of another one, as in the app: with the back button.
class _Opened extends StatefulWidget {
  const _Opened(this.page);

  final Widget page;

  @override
  State<_Opened> createState() => _OpenedState();
}

class _OpenedState extends State<_Opened> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => widget.page)),
    );
  }

  @override
  Widget build(BuildContext context) => const Scaffold();
}

/// iPhone status bar at 08:00, the sample clock: time on the left, signal, Wi-Fi and battery on the right.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.dark, this.ipad = false});

  final bool dark;
  final bool ipad;

  @override
  Widget build(BuildContext context) {
    final c = dark ? Colors.white : Colors.black;
    return SizedBox(
      height: ipad ? 32 : 62,
      child: Padding(
        padding: ipad ? const EdgeInsets.fromLTRB(24, 9, 20, 0) : const EdgeInsets.fromLTRB(52, 21, 36, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '08:00',
              style: TextStyle(
                fontFamily: 'Roboto',
                fontSize: ipad ? 13 : 17,
                fontWeight: FontWeight.w600,
                color: c,
                height: 1.2,
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: [
                  for (final h in [4.0, 6.5, 9.0, 11.5])
                    Container(
                      width: 3.2,
                      height: h,
                      margin: const EdgeInsets.only(right: 1.8, top: 0),
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(1)),
                    ),
                  const SizedBox(width: 5),
                  Icon(CupertinoIcons.wifi, size: 17, color: c),
                  const SizedBox(width: 6),
                  Container(
                    width: 25,
                    height: 12,
                    padding: const EdgeInsets.all(1.6),
                    decoration: BoxDecoration(
                      border: Border.all(color: c.withValues(alpha: 0.4)),
                      borderRadius: BorderRadius.circular(3.5),
                    ),
                    child: Container(
                      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(1.8)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await s.loadFonts();
    LineColors.current = LineColors.fromJson(
      jsonDecode(File('assets/line_colors.json').readAsStringSync()) as Map<String, Object?>,
    );
  });

  final key = GlobalKey();

  Future<void> shot(WidgetTester tester, String lang, String name, Widget home, {bool dark = false}) async {
    // 6.9" iPhone: 440 × 956 points at 3×, status bar 62 pt, home indicator 34 pt.
    tester.view.physicalSize = const Size(1320, 2868);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    tester.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      final app = await s.app(
        home is HomeShell || home is SearchScreen ? home : _Opened(home),
        brightness: dark ? Brightness.dark : Brightness.light,
        platform: TargetPlatform.iOS,
        locale: Locale(lang),
        repository: StoreRepository(lang),
      );
      await tester.pumpWidget(
        // No repaint boundary of its own: the golden is then taken from the whole view, at 3×.
        Directionality(
          key: key,
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              app,
              _StatusBar(dark: dark),
            ],
          ),
        ),
      );
      // The page is opened after the first frame; pictures on it are decoded for real.
      for (var i = 0; i < 4; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 400));
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('../store/screenshots/$lang/$name.png'));
  }

  /// iPad 13" on its side: 1376 × 1032 points at 2×. [pages] are opened beside the tabs, one after the other.
  Future<void> ipad(
    WidgetTester tester,
    String lang,
    String name, {
    int tab = 0,
    String? search,
    List<Widget> pages = const [],
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(2752, 2064);
    tester.view.devicePixelRatio = 2;
    tester.view.display.size = const Size(2752, 2064);
    tester.view.display.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
    tester.view.viewPadding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await tester.runAsync(() async {
      final app = await s.app(
        HomeShell(initialTab: tab, now: s.now),
        brightness: dark ? Brightness.dark : Brightness.light,
        platform: TargetPlatform.iOS,
        locale: Locale(lang),
        repository: StoreRepository(lang),
      );
      await tester.pumpWidget(
        Directionality(
          key: key,
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              app,
              _StatusBar(dark: dark, ipad: true),
            ],
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      if (search != null) {
        await tester.enterText(find.byType(EditableText), search);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 400));
        FocusManager.instance.primaryFocus?.unfocus();
      }
      for (final (i, page) in pages.indexed) {
        if (i == 0) {
          final left = find.byType(tab == 2 ? SearchScreen : FavoritesScreen);
          SplitView.open(tester.element(left), (_) => page);
        } else {
          final top = tester.element(find.byWidget(pages[i - 1]));
          Navigator.of(top).push(MaterialPageRoute<void>(builder: (_) => page));
        }
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 400));
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    });
    await tester.pumpAndSettle();
    await expectLater(find.byKey(key), matchesGoldenFile('../store/screenshots/$lang/ipad/$name.png'));
  }

  final ic8 = s.hbDeps.firstWhere((d) => d.line == 'IC8');
  for (final lang in ['en', 'de', 'fr', 'it']) {
    group(lang, () {
      testWidgets('favourites', (t) => shot(t, lang, '1_favourites', HomeShell(initialTab: 0, now: s.now)));
      testWidgets('tram stop', (t) => shot(t, lang, '2_departures', DeparturesScreen(stop: s.stauffacher, now: s.now)));
      testWidgets('station', (t) => shot(t, lang, '3_station', DeparturesScreen(stop: s.hb, now: s.now)));
      testWidgets(
        'journey',
        (t) => shot(
          t,
          lang,
          '4_journey',
          TripScreen(departure: StoreRepository(lang).localized(ic8), from: s.hb, now: s.now),
        ),
      );
      testWidgets(
        'goes on as another line',
        (t) => shot(
          t,
          lang,
          '5_continues',
          TripScreen(
            departure: s.bus217,
            from: const Stop(ref: 'pObfelden, Unterlunnern', name: 'Obfelden, Unterlunnern'),
            now: s.now,
          ),
        ),
      );
      testWidgets('timetable as PDF', (t) async {
        final real = pdfSystem;
        pdfSystem = _StorePdf(lang);
        addTearDown(() => pdfSystem = real);
        const stop = Stop(ref: 'ch:1:sloid:90933', name: 'Winterthur, Dättnau', lat: 47.47, lon: 8.69);
        const end = Stop(ref: 'x', name: 'Winterthur, Technorama');
        final direction = LineDirection(
          stop: stop,
          line: '5',
          feedStart: DateTime(2026, 12, 13),
          feedEnd: DateTime(2027, 12, 11),
          patterns: [
            LinePattern(
              id: 1,
              headsign: end.name,
              operator: 'Stadtbus Winterthur',
              mode: TransportMode.bus,
              stops: const [(stop, 0), (end, 2700)],
              trips: [(8 * 3600, Uint8List(46)..fillRange(0, 46, 255))],
            ),
          ],
        );
        final timetable = StopTimetable.of(direction, DateTime(2026, 12, 14))!;
        await shot(t, lang, '6_timetable', PdfScreen(pdf: Uint8List(0), timetable: timetable));
        await t.pumpWidget(const SizedBox());
        await ipad(
          t,
          lang,
          '4_timetable',
          pages: [
            DeparturesScreen(stop: s.hb, now: s.now),
            PdfScreen(pdf: Uint8List(0), timetable: timetable),
          ],
        );
      });
      testWidgets(
        'iPad: tram stop',
        (t) => ipad(
          t,
          lang,
          '1_departures',
          pages: [DeparturesScreen(stop: s.stauffacher, now: s.now)],
        ),
      );
      testWidgets(
        'iPad: station',
        (t) => ipad(
          t,
          lang,
          '2_station',
          tab: 2,
          search: 'zürich',
          pages: [DeparturesScreen(stop: s.hb, now: s.now)],
        ),
      );
      testWidgets(
        'iPad: journey',
        (t) => ipad(
          t,
          lang,
          '3_journey',
          pages: [
            DeparturesScreen(stop: s.hb, now: s.now),
            TripScreen(departure: StoreRepository(lang).localized(ic8), from: s.hb, now: s.now),
          ],
        ),
      );
      testWidgets(
        'iPad: dark',
        (t) => ipad(
          t,
          lang,
          '5_dark',
          pages: [DeparturesScreen(stop: s.stauffacher, now: s.now)],
          dark: true,
        ),
      );
      testWidgets(
        'arrivals',
        (t) => shot(t, lang, '7_arrivals', DeparturesScreen(stop: s.hb, now: s.now, arrivals: true)),
      );
      testWidgets('search', (t) => shot(t, lang, '8_search', const SearchScreen(initialQuery: 'zürich st')));
      testWidgets(
        'dark',
        (t) => shot(t, lang, '9_dark', DeparturesScreen(stop: s.stauffacher, now: s.now), dark: true),
      );
    });
  }
}
