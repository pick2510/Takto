import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The app as a program on Linux, Windows or the Mac.
bool get isDesktop =>
    !kIsWeb &&
    switch (defaultTargetPlatform) {
      TargetPlatform.linux || TargetPlatform.windows || TargetPlatform.macOS => true,
      _ => false,
    };

/// "Share" opens the page in the PDF viewer there.
bool get opensPdf => isDesktop && defaultTargetPlatform != TargetPlatform.macOS;

/// Lists can also be dragged with the mouse, or nobody could pull to refresh.
class DesktopScrollBehavior extends MaterialScrollBehavior {
  const DesktopScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {...super.dragDevices, PointerDeviceKind.mouse};
}

/// Keeps the screens, made for a phone, at a readable width in a wide window, and goes back with
/// Escape or Alt+Left.
class DesktopFrame extends StatelessWidget {
  const DesktopFrame({super.key, required this.navigator, required this.child});

  final GlobalKey<NavigatorState> navigator;
  final Widget child;

  static const maxWidth = 720.0;

  @override
  Widget build(BuildContext context) {
    void back() => navigator.currentState?.maybePop();
    final media = MediaQuery.of(context);
    final width = math.min(media.size.width, maxWidth);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): back,
        const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): back,
      },
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Center(
          child: SizedBox(
            width: width,
            child: ClipRect(
              child: MediaQuery(
                data: media.copyWith(size: Size(width, media.size.height)),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
