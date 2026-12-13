// iOS 26 style "Liquid Glass", drawn by Flutter: blurred, lightly tinted
// surfaces with a bright rim, floating above the content. Only used on Apple
// platforms; Android keeps Material.
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import 'adaptive.dart';

/// A glass surface in [shape] (a capsule by default) around [child].
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.shape = const StadiumBorder(), this.shadow = true});

  final Widget child;
  final OutlinedBorder shape;

  /// A soft shadow lifts floating bars off the content; small buttons in the
  /// top bar sit on the page and need none.
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Light: milky white; dark: a faint white veil over the dark content.
    final fill = dark
        ? [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.07)]
        : [Colors.white.withValues(alpha: 0.82), Colors.white.withValues(alpha: 0.58)];
    final rim = dark ? Colors.white.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.9);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: shape,
        shadows: [
          if (shadow)
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.45 : 0.14),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: shape.copyWith(
                side: BorderSide(color: rim, width: 0.8, strokeAlign: BorderSide.strokeAlignInside),
              ),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: fill),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

/// One tab of [GlassTabBar].
class GlassTab {
  const GlassTab({required this.icon, required this.label, IconData? activeIcon}) : activeIcon = activeIcon ?? icon;

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// The iOS 26 tab bar: a glass capsule floating above the content, the
/// selected tab on a tinted pill that slides between tabs.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({super.key, required this.tabs, required this.current, required this.onTap});

  final List<GlassTab> tabs;
  final int current;
  final ValueChanged<int> onTap;

  static const height = 64.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      // On phones with a home indicator the bar sits just above it.
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottom > 0 ? bottom - 6 : 12),
      child: Glass(
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth / tabs.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutBack,
                      left: w * current,
                      top: 0,
                      bottom: 0,
                      width: w,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: const StadiumBorder(),
                          color: cs.primary.withValues(
                            alpha: Theme.of(context).brightness == Brightness.dark ? 0.28 : 0.13,
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, tab) in tabs.indexed)
                          Expanded(
                            child: _TabButton(tab: tab, selected: i == current, onTap: () => onTap(i)),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.selected, required this.onTap});

  final GlassTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = selected ? cs.primary : cs.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? tab.activeIcon : tab.icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(
              tab.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// A button in the top bar: a round glass button on Apple platforms, a plain
/// icon button on Android. [appleIcon] is the SF-style icon for iOS.
class BarButton extends StatelessWidget {
  const BarButton({
    super.key,
    required this.icon,
    required this.appleIcon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final IconData appleIcon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (!isApple(context)) return IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: onPressed);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: GlassCircleButton(icon: appleIcon, tooltip: tooltip, onPressed: onPressed),
    );
  }
}

/// A 44 pt round glass button, the size of iOS 26 bar buttons.
class GlassCircleButton extends StatefulWidget {
  const GlassCircleButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  State<GlassCircleButton> createState() => _GlassCircleButtonState();
}

class _GlassCircleButtonState extends State<GlassCircleButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.tooltip,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onPressed,
        // Glass swells slightly under the finger, as on iOS 26.
        child: AnimatedScale(
          scale: _down ? 1.12 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Glass(
            shape: const CircleBorder(),
            shadow: false,
            child: SizedBox.square(dimension: 44, child: Icon(widget.icon, size: 22, color: cs.onSurface)),
          ),
        ),
      ),
    );
  }
}

/// The back button of pushed screens on Apple platforms: a glass circle with a
/// chevron. Null elsewhere, so the AppBar adds its own.
Widget? glassBackButton(BuildContext context) {
  if (!isApple(context) || !(ModalRoute.of(context)?.canPop ?? false)) return null;
  return Center(
    child: GlassCircleButton(
      icon: CupertinoIcons.chevron_left,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () => Navigator.of(context).maybePop(),
    ),
  );
}

/// Width for the AppBar's leading slot that fits [glassBackButton].
double? glassLeadingWidth(BuildContext context) => isApple(context) ? 64 : null;

/// The right margin after the last bar button on Apple platforms (iOS keeps
/// 16 pt to the edge); nothing on Android.
class BarEdge extends StatelessWidget {
  const BarEdge({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(width: isApple(context) ? 12 : 0);
}

/// Title style of pushed screens on Apple platforms: 17 pt semibold, centred
/// between the glass buttons, as in iOS. Null elsewhere (theme default).
TextStyle? pushedTitleStyle(BuildContext context) => isApple(context)
    ? Theme.of(context).textTheme.titleMedium!.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
        letterSpacing: 0,
      )
    : null;
