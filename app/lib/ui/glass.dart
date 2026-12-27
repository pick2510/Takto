// iOS 26/27 "Liquid Glass" on Apple platforms, from liquid_glass_widgets
// (Flutter shaders: refraction, specular rim, liquid touch lenses). Android
// keeps Material. The rest of the app only uses the names in this file, so the
// glass library stays replaceable.
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTabBar;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' as lg;
import 'package:material_ui/material_ui.dart';

import '../data/settings_store.dart' show GlassLook;
import '../l10n/l10n.dart';
import 'adaptive.dart';
import 'split_view.dart';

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
    if (!glassDrawn) {
      // An opaque Cupertino bar: a translucent one would blur what is under it on every frame too.
      return CupertinoTabBar(
        currentIndex: current,
        onTap: onTap,
        activeColor: cs.primary,
        backgroundColor: cs.surfaceContainer,
        items: [
          for (final t in tabs)
            BottomNavigationBarItem(icon: Icon(t.icon), activeIcon: Icon(t.activeIcon), label: t.label),
        ],
      );
    }
    // As the iPhone's own tab bar: 10 pt labels that don't grow with the system
    // text size, so long ones ("Einstellungen", "Paramètres") stay inside their tab.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1,
      child: lg.GlassTabBar.bottom(
        selectedIndex: current,
        onTabSelected: onTap,
        selectedIconColor: cs.primary,
        selectedLabelColor: cs.primary,
        labelFontSize: 10,
        tabs: [for (final t in tabs) lg.GlassTab(icon: Icon(t.icon), activeIcon: Icon(t.activeIcon), label: t.label)],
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
    child: !glassDrawn
        ? SizedBox.square(
            dimension: 44,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerHigh,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: Semantics(
                  button: true,
                  label: tooltip,
                  child: Icon(icon, size: 22, color: Theme.of(context).colorScheme.onSurface),
                ),
              ),
            ),
          )
        : lg.GlassIconButton(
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
  if (!isApple(context) || !(ModalRoute.of(context)?.canPop ?? false) || !SplitView.showsBack(context)) return null;
  return Center(
    child: GlassCircleButton(
      icon: CupertinoIcons.chevron_left,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () => Navigator.of(context).maybePop(),
    ),
  );
}

/// iOS 26's scroll edge effect: what scrolls under the top bar (and, with [bottom], under the
/// floating tab bar) dissolves in a graduated blur, the package's progressive-blur shader, instead
/// of ending at a hard edge. The body of a screen whose Scaffold sets [extendBehindBar]; elsewhere
/// [child] as it is.
class ScrollEdge extends StatelessWidget {
  const ScrollEdge({super.key, required this.child, this.bottom = false});

  final Widget child;

  /// Also at the bottom: above the glass tab bar on tab screens, above the home indicator on
  /// pushed screens. Off for screens whose content never reaches the bottom edge.
  final bool bottom;

  @override
  Widget build(BuildContext context) {
    // Browsers draw the progressive-blur shader as frosted bands over content at rest (Safari on
    // iPhone): the web keeps plain edges, with the content below the top bar (extendBehindBar).
    if (!isApple(context) || kIsWeb) return child;
    // Inside the body, the padding includes the bars the content scrolls under.
    final pad = MediaQuery.paddingOf(context);
    // The whole body, also when the content is shorter (the journey's scroll view takes only the
    // height of its stops): the edges belong at the screen's edges, not at the content's.
    return SizedBox.expand(
      child: lg.GlassScrollEdgeEffect(
        style: lg.GlassScrollEdgeStyle.blur,
        // Top: exactly the bar, so content at rest starts below it and stays sharp. Bottom: higher
        // than the tab bar, whose glass would otherwise hide the whole fade; as on iOS, a long list
        // dissolves before it reaches the bar.
        topFadeHeight: pad.top,
        fadeBottom: bottom,
        bottomFadeHeight: pad.bottom + 40,
        child: child,
      ),
    );
  }
}

/// Whether the Liquid Glass is drawn. Browsers draw its shaders without the GPU path the apps
/// have: on an iPad, scrolling a board with the glass bars ran at 3 frames a second instead of 44
/// (headless Chrome as an iPad). The web keeps the iOS layout and icons with plain bars instead.
const glassDrawn = !kIsWeb;

/// For Scaffold.extendBodyBehindAppBar: on Apple platforms content scrolls on under the
/// transparent top bar (see [ScrollEdge]); Android keeps its solid Material bar, and the web,
/// which has no scroll edge, starts the content below the bar.
bool extendBehindBar(BuildContext context) => isApple(context) && !kIsWeb;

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
