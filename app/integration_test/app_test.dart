// Drives the real app on a device or simulator: downloads the national
// timetable from the GitHub release if needed, then walks through the main
// screens and takes screenshots. Run with:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//                 --target=integration_test/app_test.dart -d <device>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takto/main.dart';
import 'package:takto/ui/widgets.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Pumps frames until [finder] matches; pumpAndSettle would wait forever on
  /// progress indicators.
  Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 60)}) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $finder');
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pump(const Duration(milliseconds: 500));
  }

  /// A button by its tooltip. find.byTooltip looks for Flutter's own Tooltip class; the app's
  /// buttons (also the glass ones on iOS) use the one from material_ui.
  Finder byTooltip(String message) => find.byWidgetPredicate((w) => w is Tooltip && w.message == message);

  /// Waits for page transitions (slower on iOS), then taps the back button of
  /// the route on top.
  Future<void> back(WidgetTester t) async {
    await t.pump(const Duration(seconds: 1));
    await t.tap(byTooltip('Back').hitTestable().first);
    await t.pump(const Duration(seconds: 1));
  }

  var surfaceConverted = false;
  Future<void> shot(WidgetTester t, String name) async {
    if (Platform.isAndroid && !surfaceConverted) {
      await binding.convertFlutterSurfaceToImage();
      surfaceConverted = true;
    }
    await t.pump(const Duration(milliseconds: 300));
    await binding.takeScreenshot(name);
  }

  testWidgets('walk through the app', (t) async {
    final (app, packs) = await buildApp();
    if (packs.db == null) {
      await packs.checkForUpdate();
      expect(packs.available, isNotNull, reason: packs.error);
      await packs.install();
      expect(packs.db, isNotNull, reason: packs.error);
    }
    await t.pumpWidget(app);
    await t.pump(const Duration(seconds: 1));
    await shot(t, '01_start');

    // Search a stop and open it.
    await t.tap(find.text('Search'));
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(EditableText), 'stauffacher');
    await waitFor(t, find.text('Zürich, Stauffacher'));
    await shot(t, '02_search');
    await t.tap(find.text('Zürich, Stauffacher').first);
    await t.pump(const Duration(seconds: 1));
    await waitFor(t, find.byType(DepartureTile));
    await shot(t, '03_departures');

    // A journey.
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(DepartureTile).first);
    await waitFor(t, find.text('Zürich, Stauffacher'));
    await t.pump(const Duration(seconds: 1));
    await shot(t, '04_journey');
    await back(t);

    // Make it a favourite, then back to the start.
    final star = byTooltip('Add to favorites');
    if (star.evaluate().isNotEmpty) await t.tap(star.first);
    await back(t);
    await t.tap(find.text('Favorites'));
    await waitFor(t, find.byType(Card));
    await t.pump(const Duration(seconds: 1));
    await shot(t, '05_favorites');

    await t.tap(find.text('Settings'));
    await t.pump(const Duration(seconds: 1));
    await shot(t, '06_settings');
  });
}
