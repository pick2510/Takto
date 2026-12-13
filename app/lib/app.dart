import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoTabBar, CupertinoThemeData;
import 'package:material_ui/material_ui.dart';

import 'data/pack_manager.dart';
import 'data/repository.dart';
import 'data/settings_store.dart';
import 'ui/adaptive.dart';
import 'ui/favorites_screen.dart';
import 'ui/nearby_screen.dart';
import 'ui/search_screen.dart';
import 'ui/settings_screen.dart';

/// Makes the app's services available to every screen.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.repository,
    required this.settings,
    required this.packs,
    this.locator,
    required super.child,
  });

  final TransitRepository repository;
  final SettingsStore settings;
  final PackManager packs;

  /// Replaces GPS in tests and screenshots.
  final Future<(double, double)> Function()? locator;

  static AppScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  @override
  bool updateShouldNotify(AppScope old) =>
      repository != old.repository || settings != old.settings || packs != old.packs;
}

const _seed = Color(0xFF0B6E99);

ThemeData buildTheme(Brightness b, {TargetPlatform? platform}) {
  final scheme = ColorScheme.fromSeed(seedColor: _seed, brightness: b);
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, platform: platform);
  final apple = base.platform == TargetPlatform.iOS || base.platform == TargetPlatform.macOS;
  return base.copyWith(
    textTheme: _noTracking(base.textTheme),
    listTileTheme: const ListTileThemeData(contentPadding: EdgeInsets.symmetric(horizontal: 16)),
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, scrolledUnderElevation: 2),
    // iPhone: rows grey briefly when tapped instead of the spreading ripple;
    // chips are plain filled capsules; Cupertino controls use the app colour.
    splashFactory: apple ? NoSplash.splashFactory : null,
    chipTheme: apple
        ? ChipThemeData(
            side: BorderSide.none,
            shape: const StadiumBorder(),
            backgroundColor: scheme.surfaceContainerHigh,
          )
        : null,
    cupertinoOverrideTheme: CupertinoThemeData(primaryColor: scheme.primary, brightness: b),
  );
}

/// Material adds letter spacing (0.1 to 0.5 pt) made for Roboto. Apple's
/// system font spaces itself, so on the iPhone the extra looked spread out
/// and busy; without it text is calmer on both platforms.
TextTheme _noTracking(TextTheme t) {
  TextStyle? z(TextStyle? s) => s?.copyWith(letterSpacing: 0);
  return t.copyWith(
    displayLarge: z(t.displayLarge),
    displayMedium: z(t.displayMedium),
    displaySmall: z(t.displaySmall),
    headlineLarge: z(t.headlineLarge),
    headlineMedium: z(t.headlineMedium),
    headlineSmall: z(t.headlineSmall),
    titleLarge: z(t.titleLarge),
    titleMedium: z(t.titleMedium),
    titleSmall: z(t.titleSmall),
    bodyLarge: z(t.bodyLarge),
    bodyMedium: z(t.bodyMedium),
    bodySmall: z(t.bodySmall),
    labelLarge: z(t.labelLarge),
    labelMedium: z(t.labelMedium),
    labelSmall: z(t.labelSmall),
  );
}

class WemlinApp extends StatelessWidget {
  const WemlinApp({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wemlin',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: HomeShell(initialTab: initialTab),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;

  /// Tabs are built when first opened, so e.g. location is only requested
  /// once the user opens Nearby; afterwards they keep their state.
  late final Set<int> _opened = {widget.initialTab};

  static const _pages = [FavoritesScreen(), NearbyScreen(), SearchScreen(), SettingsScreen()];

  void _select(int i) => setState(() {
    _tab = i;
    _opened.add(i);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [for (final (i, p) in _pages.indexed) _opened.contains(i) ? p : const SizedBox.shrink()],
      ),
      bottomNavigationBar: isApple(context)
          ? CupertinoTabBar(
              currentIndex: _tab,
              onTap: _select,
              activeColor: Theme.of(context).colorScheme.primary,
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(CupertinoIcons.star),
                  activeIcon: Icon(CupertinoIcons.star_fill),
                  label: 'Favorites',
                ),
                BottomNavigationBarItem(
                  icon: Icon(CupertinoIcons.location),
                  activeIcon: Icon(CupertinoIcons.location_fill),
                  label: 'Nearby',
                ),
                BottomNavigationBarItem(icon: Icon(CupertinoIcons.search), label: 'Search'),
                BottomNavigationBarItem(
                  icon: Icon(CupertinoIcons.gear),
                  activeIcon: Icon(CupertinoIcons.gear_solid),
                  label: 'Settings',
                ),
              ],
            )
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.star_outline),
                  selectedIcon: Icon(Icons.star),
                  label: 'Favorites',
                ),
                NavigationDestination(
                  icon: Icon(Icons.near_me_outlined),
                  selectedIcon: Icon(Icons.near_me),
                  label: 'Nearby',
                ),
                NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune),
                  label: 'Settings',
                ),
              ],
            ),
    );
  }
}
