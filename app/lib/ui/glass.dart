// iOS 26/27 "Liquid Glass" on Apple platforms, from liquid_glass_widgets
// (Flutter shaders: refraction, specular rim, liquid touch lenses). Android
// keeps Material. The rest of the app only uses the names in this file, so the
// glass library stays replaceable.
import 'dart:ui' show ImageFilter;

import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;
import 'package:material_ui/material_ui.dart';

import '../data/settings_store.dart' show GlassLook;
import '../l10n/l10n.dart';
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

/// The iOS tab bar: a floating Liquid Glass capsule; the selected tab sits on a
/// glass lens that slides and stretches between tabs.
class GlassTabBar extends StatelessWidget {
  const GlassTabBar({super.key, required this.tabs, required this.current, required this.onTap});

  final List<GlassTab> tabs;
  final int current;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return lg.GlassTabBar.bottom(
      selectedIndex: current,
      onTabSelected: onTap,
      selectedIconColor: cs.primary,
      selectedLabelColor: cs.primary,
      tabs: [for (final t in tabs) lg.GlassTab(icon: Icon(t.icon), activeIcon: Icon(t.activeIcon), label: t.label)],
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

/// A 44 pt round Liquid Glass button, the size of iOS bar buttons.
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    excludeFromSemantics: true,
    child: lg.GlassIconButton(
      icon: Icon(icon, size: 22, color: Theme.of(context).colorScheme.onSurface),
      onPressed: onPressed,
      buttonSize: lg.GlassButtonSize.large,
      semanticLabel: tooltip,
    ),
  );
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

/// Applies the user's [GlassLook] to every glass widget below, live.
Widget glassAppearance({required GlassLook look, required Widget child}) {
  final tinted = look == GlassLook.tinted
      ? lg.GlassTheme(
          data: lg.GlassThemeData(
            light: lg.GlassThemeVariant(
              settings: lg.GlassThemeSettings.ios27Light.copyWith(
                glassColor: const Color(0xD9F2F2F7),
                frost: 14,
                frostOpacity: 0.8,
              ),
            ),
            dark: lg.GlassThemeVariant(
              settings: lg.GlassThemeSettings.ios27Dark.copyWith(
                glassColor: const Color(0xCC2C2C2E),
                frost: 14,
                frostOpacity: 0.8,
              ),
            ),
          ),
          child: child,
        )
      : child;
  // null: follow the system (Increase Contrast).
  return lg.GlassAccessibilityScope(reduceTransparency: look == GlassLook.frosted ? true : null, child: tinted);
}

/// Settings row on Apple platforms: clear, tinted or frosted glass, switched live.
class GlassLookTile extends StatelessWidget {
  const GlassLookTile({super.key, required this.value, required this.onChanged});

  final GlassLook value;
  final ValueChanged<GlassLook> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = {GlassLook.clear: t.glassClear, GlassLook.tinted: t.glassTinted, GlassLook.frosted: t.glassFrosted};
    return ListTile(
      leading: settingsIcon(context, Icons.blur_on, CupertinoIcons.drop, CupertinoColors.systemTeal),
      title: Text(t.glassSetting),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.glassHint),
            const SizedBox(height: 10),
            lg.GlassSegmentedControl(
              segments: [for (final l in GlassLook.values) lg.GlassSegment(label: labels[l]!)],
              selectedIndex: value.index,
              onSegmentSelected: (i) => onChanged(GlassLook.values[i]),
              // The app's font (system font on the iPhone) instead of the package's own style.
              selectedTextStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              unselectedTextStyle: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    );
  }
}

/// One action of a [BarButtonGroup].
class BarAction {
  const BarAction({required this.icon, required this.appleIcon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final IconData appleIcon;
  final String tooltip;
  final VoidCallback onPressed;
}

/// Related top bar buttons: on Apple platforms one glass capsule with several
/// icons (as iOS 26 groups bar buttons), elsewhere plain icon buttons.
class BarButtonGroup extends StatelessWidget {
  const BarButtonGroup({super.key, required this.actions});

  final List<BarAction> actions;

  @override
  Widget build(BuildContext context) {
    if (!isApple(context)) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (final a in actions) IconButton(tooltip: a.tooltip, icon: Icon(a.icon), onPressed: a.onPressed)],
      );
    }
    final color = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: lg.GlassButtonGroup.icons(
        iconSize: 22,
        itemPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        items: [
          for (final a in actions)
            lg.GlassButtonGroupItem(
              icon: Icon(a.appleIcon, color: color),
              label: a.tooltip,
              onTap: a.onPressed,
            ),
        ],
      ),
    );
  }
}
