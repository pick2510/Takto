import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:takto/ui/desktop.dart';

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

  testWidgets('a wide window keeps the screens at a readable width; Escape goes back', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.binding.setSurfaceSize(const Size(1400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        builder: (_, child) => DesktopFrame(navigator: navigator, child: child!),
        home: const Scaffold(body: Text('first')),
      ),
    );
    expect(tester.getSize(find.byType(Scaffold)).width, DesktopFrame.maxWidth);
    expect(MediaQuery.sizeOf(tester.element(find.text('first'))).width, DesktopFrame.maxWidth);

    navigator.currentState!.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('second'))));
    await tester.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('second'), findsNothing);
    // Nothing to go back to: stays.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('first'), findsOneWidget);

    await tester.binding.setSurfaceSize(const Size(480, 800));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Scaffold)).width, 480);
  });
}
