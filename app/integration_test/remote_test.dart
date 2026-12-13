// Drives the real app without the downloaded timetable: everything is read
// from the server copy on GitHub Pages, as needed. Build without an API key,
// so departures come from the timetable:
//
//   flutter drive --driver=test_driver/integration_test.dart \
//                 --target=integration_test/remote_test.dart -d <device>
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wemlin/main.dart';
import 'package:wemlin/ui/widgets.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(WidgetTester t, Finder finder, {Duration timeout = const Duration(seconds: 60)}) async {
    final end = DateTime.now().add(timeout);
    while (finder.evaluate().isEmpty) {
      if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $finder');
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.pump(const Duration(milliseconds: 500));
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

  testWidgets('works without the download', (t) async {
    final (app, packs) = await buildApp();
    if (packs.db != null) await packs.remove();
    await t.pumpWidget(app);
    final sw = Stopwatch()..start();
    final tt = await packs.timetable();
    expect(tt, isNotNull, reason: 'server copy unreachable');
    expect(packs.usingRemote, isTrue);
    debugPrint('server copy opened in ${sw.elapsedMilliseconds} ms');

    await t.tap(find.text('Search'));
    await t.pump(const Duration(milliseconds: 500));
    sw.reset();
    await t.enterText(find.byType(EditableText), 'zurich hb');
    await waitFor(t, find.text('Zürich HB'));
    debugPrint('search in ${sw.elapsedMilliseconds} ms');
    await shot(t, 'r1_search');
    sw.reset();
    await t.tap(find.text('Zürich HB').first);
    await waitFor(t, find.byType(DepartureTile));
    debugPrint('Zürich HB board in ${sw.elapsedMilliseconds} ms');
    await shot(t, 'r2_departures');

    await t.pump(const Duration(seconds: 1));
    sw.reset();
    await t.tap(find.byType(DepartureTile).first);
    await waitFor(t, find.text('Zürich HB'));
    debugPrint('journey in ${sw.elapsedMilliseconds} ms');
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'r3_journey');
    await t.tap(find.byTooltip('Back').hitTestable().first);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byTooltip('Back').hitTestable().first);
    await t.pump(const Duration(seconds: 1));

    await t.tap(find.text('Settings'));
    await waitFor(t, find.textContaining('read from the server as needed'));
    await shot(t, 'r4_settings');
  });
}
