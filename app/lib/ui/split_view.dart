import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import 'adaptive.dart';
import 'desktop.dart';
import 'widgets.dart';

/// Whether the screen is large enough for two columns (iPad, computers, also in the browser), however
/// narrow the window is right now. Phones keep the plain stack of screens.
bool splitCapable(BuildContext context) {
  if (isDesktop) return true;
  final display = View.of(context).display;
  // Browsers give the screen in logical pixels already.
  if (kIsWeb) return display.size.shortestSide >= 600;
  return Theme.of(context).platform == TargetPlatform.iOS &&
      display.size.shortestSide / display.devicePixelRatio >= 600;
}

/// Two columns in a wide window: the tabs on the left, the stop, journey or PDF opened from them on
/// the right. In a narrow one (Split View, Slide Over) a single stack, as on the phone. Resizing the
/// window keeps both the tabs and what is open.
class SplitView extends StatefulWidget {
  const SplitView({super.key, required this.tabs});

  final Widget tabs;

  static const minWidth = 720.0;
  static const _rootName = 'split-root';

  static bool isWide(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_SplitScope>()?.wide ?? false;

  /// Opens a screen from one of the tabs: beside them if there is room, replacing what was open.
  static void open(BuildContext context, WidgetBuilder builder) {
    final split = context.getInheritedWidgetOfExactType<_SplitScope>();
    if (split == null) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: builder));
    } else {
      split.detail.currentState!.pushAndRemoveUntil(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: _rootName),
          builder: builder,
        ),
        (r) => r.isFirst,
      );
    }
  }

  /// Whether the screen gets a back button: not the one next to the tabs, it leads nowhere.
  static bool showsBack(BuildContext context) =>
      !(isWide(context) && ModalRoute.of(context)?.settings.name == _rootName);

  @override
  State<SplitView> createState() => _SplitViewState();
}

class _SplitViewState extends State<SplitView> {
  final _detail = GlobalKey<NavigatorState>();

  /// Moves the tabs with their state between the left column and the bottom of the stack.
  final _tabs = GlobalKey();

  void _back() => _detail.currentState?.maybePop();

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final wide = width >= SplitView.minWidth;
    final left = (width * 0.36).clamp(320.0, 400.0);
    final tabs = KeyedSubtree(key: _tabs, child: widget.tabs);
    MediaQueryData column(double width) => media.copyWith(size: Size(width, media.size.height));

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _back,
        // In the browser these keys are its own back button.
        if (!kIsWeb) const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
      },
      child: _SplitScope(
        wide: wide,
        detail: _detail,
        tabs: tabs,
        child: Row(
          children: [
            if (wide) ...[
              SizedBox(
                width: left,
                child: MediaQuery(data: column(left).removePadding(removeRight: true), child: tabs),
              ),
              VerticalDivider(width: 1, thickness: 1, color: Theme.of(context).colorScheme.outlineVariant),
            ],
            Expanded(
              child: MediaQuery(
                data: wide ? column(width - left - 1).removePadding(removeLeft: true) : media,
                // Pages slide in from the right edge of the column, not from over the tabs.
                child: ClipRect(
                  // The back button of the browser closes the screen on top here, then leaves the app.
                  child: NavigatorPopHandler<void>(
                    onPopWithResult: (_) => _back(),
                    child: Navigator(
                      key: _detail,
                      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => const _Bottom()),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplitScope extends InheritedWidget {
  const _SplitScope({required this.wide, required this.detail, required this.tabs, required super.child});

  final bool wide;
  final GlobalKey<NavigatorState> detail;
  final Widget tabs;

  @override
  bool updateShouldNotify(_SplitScope old) => wide != old.wide || tabs != old.tabs;
}

/// The bottom of the stack: the tabs, or beside them a hint while nothing is open.
class _Bottom extends StatelessWidget {
  const _Bottom();

  @override
  Widget build(BuildContext context) {
    final split = context.dependOnInheritedWidgetOfExactType<_SplitScope>()!;
    if (!split.wide) return split.tabs;
    return Scaffold(
      body: EmptyState(icon: pickIcon(context, Icons.departure_board, CupertinoIcons.tram_fill), text: t.chooseStop),
    );
  }
}
