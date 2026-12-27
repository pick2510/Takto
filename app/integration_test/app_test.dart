// Drives the real app on a device or simulator: downloads the national
// timetable from the GitHub release if needed, then walks through the main
// screens and takes screenshots. Run with:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//                 --target=integration_test/app_test.dart -d <device>
//
// On Linux, Windows and the Mac: flutter test integration_test/app_test.dart -d <linux|windows|macos>;
// the screenshots are written to the folder it prints.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takto/l10n/l10n.dart' show t;
import 'package:takto/main.dart';
import 'package:takto/ui/desktop.dart';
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
    if (isDesktop) {
      // The plugin takes no screenshots there: draw the window's content into a picture.
      final view = binding.renderViews.first;
      // ignore: invalid_use_of_protected_member
      final image = await (view.layer! as OffsetLayer).toImage(view.paintBounds);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${Directory.systemTemp.path}/takto_screenshots/$name.png');
      await file.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
      debugPrint('screenshot: ${file.path}');
      return;
    }
    await binding.takeScreenshot(name);
  }

  testWidgets('walk through the app', (tester) async {
    final (app, packs) = await buildApp();
    if (packs.db == null) {
      await packs.checkForUpdate();
      expect(packs.available, isNotNull, reason: packs.error);
      await packs.install();
      expect(packs.db, isNotNull, reason: packs.error);
    }
    await tester.pumpWidget(app);
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '01_start');

    // Search a stop and open it.
    await tester.tap(find.text('Search'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(EditableText), 'stauffacher');
    await waitFor(tester, find.text('Zürich, Stauffacher'));
    await shot(tester, '02_search');
    await tester.tap(find.text('Zürich, Stauffacher').first);
    await tester.pump(const Duration(seconds: 1));
    await waitFor(tester, find.byType(DepartureTile));
    await shot(tester, '03_departures');

    // A journey.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(DepartureTile).first);
    await waitFor(tester, find.text('Zürich, Stauffacher'));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '04_journey');
    await back(tester);

    // Make it a favourite, then back to the start.
    final star = byTooltip('Add to favorites');
    if (star.evaluate().isNotEmpty) await tester.tap(star.first);
    // On an iPad the board stays open beside the tabs.
    if (byTooltip('Back').hitTestable().evaluate().isNotEmpty) await back(tester);
    await tester.tap(find.text('Favorites'));
    await waitFor(tester, find.byType(Card));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '05_favorites');

    await tester.tap(find.text('Settings'));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '06_settings');

    // The timetable of a line as a PDF: drawn by another library on each desktop system.
    if (!isDesktop) return;
    await tester.tap(find.text('Favorites'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Zürich, Stauffacher').hitTestable().first);
    await waitFor(tester, find.byType(DepartureTile).hitTestable());
    await tester.tap(
      find.descendant(of: find.byType(DepartureTile).hitTestable().first, matching: find.byType(LineBadge)),
    );
    await waitFor(tester, find.text(t.timetableAsPdf));
    await tester.tap(find.text(t.timetableAsPdf));
    final direction = find.textContaining(RegExp('^${RegExp.escape(t.towards('').trim())} '));
    await waitFor(tester, find.text(t.chooseDirection));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(direction.hitTestable().last);
    await waitFor(tester, find.byType(RawImage));
    await tester.pump(const Duration(seconds: 1));
    await shot(tester, '07_pdf');
  });
}
