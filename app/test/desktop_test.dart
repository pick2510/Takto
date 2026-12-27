import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takto/app.dart';
import 'package:takto/ui/departures_screen.dart';
import 'package:takto/ui/desktop.dart';
import 'package:takto/ui/trip_screen.dart';
import 'package:takto/ui/widgets.dart';

import 'screenshots_test.dart' as s;

void main() {
  test('phones are no desktop', () {
    for (final (p, desktop, opens) in [
      (TargetPlatform.android, false, false),
      (TargetPlatform.iOS, false, false),
      (TargetPlatform.linux, true, true),
      (TargetPlatform.windows, true, true),
      (TargetPlatform.macOS, true, false),
    ]) {
      debugDefaultTargetPlatformOverride = p;
      expect((isDesktop, opensPdf), (desktop, opens), reason: '$p');
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a very wide window keeps the columns at a readable width', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(2000, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (_, child) => DesktopFrame(child: child!),
        home: const Scaffold(body: Text('first')),
      ),
    );
    expect(tester.getSize(find.byType(Scaffold)).width, DesktopFrame.maxWidth);
    expect(MediaQuery.sizeOf(tester.element(find.text('first'))).width, DesktopFrame.maxWidth);
  });

  Future<void> open(WidgetTester tester, Size size, {Size display = const Size(1032, 1376)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.display.devicePixelRatio = 1;
    tester.view.display.size = display;
    addTearDown(tester.view.reset);
    addTearDown(tester.view.display.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(await s.app(HomeShell(now: s.now), platform: TargetPlatform.iOS));
    });
    await tester.pumpAndSettle();
  }

  final back = find.byWidgetPredicate((w) => w is Tooltip && w.message == 'Back').hitTestable();
  Finder board() => find.byType(DeparturesScreen).hitTestable();

  testWidgets('iPad: stop beside the tabs, journey on top of it, Escape goes back', (tester) async {
    await open(tester, const Size(1376, 1032));
    expect(find.text('Choose a stop on the left.'), findsOneWidget);
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(board()).dx, greaterThan(300));
    expect(find.text('Favorites').hitTestable(), findsWidgets);
    expect(back, findsNothing); // nowhere to go back to

    await tester.tap(find.byType(DepartureTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsOneWidget);
    expect(back, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsNothing);
    expect(board(), findsOneWidget);

    // Another stop replaces the open one instead of piling up.
    await tester.tap(find.byType(Card).last);
    await tester.pumpAndSettle();
    expect(find.byType(DeparturesScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('iPad: narrowing the window keeps the open stop and the tabs', (tester) async {
    await open(tester, const Size(1376, 1032));
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(DeparturesScreen));

    tester.view.physicalSize = const Size(400, 1032);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(DeparturesScreen)), same(state));
    expect(tester.getSize(board()).width, 400);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(find.byType(DeparturesScreen), findsNothing);
    await tester.tap(find.text('Settings').hitTestable());
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(1376, 1032);
    await tester.pumpAndSettle();
    expect(find.text('Offline timetable'.toUpperCase()).hitTestable(), findsOneWidget); // still on Settings
    expect(find.text('Choose a stop on the left.'), findsOneWidget);
  });

  testWidgets('the system back button closes the journey, then the stop', (tester) async {
    await open(tester, const Size(1376, 1032));
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DepartureTile).first);
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(TripScreen), findsNothing);
    expect(board(), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Choose a stop on the left.'), findsOneWidget);
    expect(await tester.binding.handlePopRoute(), isFalse); // nothing left to close: leaves the app
  });

  testWidgets('iPhone on its side: one column', (tester) async {
    await open(tester, const Size(956, 440), display: const Size(440, 956));
    expect(find.text('Choose a stop on the left.'), findsNothing);
    await tester.tap(find.byType(Card).first);
    await tester.pumpAndSettle();
    expect(tester.getSize(board()).width, 956);
    expect(back, findsOneWidget);
  });
}
