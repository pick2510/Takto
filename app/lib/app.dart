import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoThemeData;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'data/pack_manager.dart';
import 'data/repository.dart';
import 'data/settings_store.dart';
import 'ui/adaptive.dart';
import 'ui/desktop.dart';
import 'ui/glass.dart';
import 'ui/favorites_screen.dart';
import 'ui/nearby_screen.dart';
import 'ui/search_screen.dart';
import 'ui/settings_screen.dart';
import 'ui/split_view.dart';
import 'ui/system_theme.dart';
import 'l10n/l10n.dart';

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
    // iOS: the tabs carry a bold title on the left, like the large titles of the system apps;
    // pushed screens override it with [pushedTitle].
    // iOS: the bar is see-through and content scrolls on beneath it, frosted by ScrollEdge.
    appBarTheme: AppBarTheme(
      backgroundColor: apple ? Colors.transparent : scheme.surface,
      surfaceTintColor: apple ? Colors.transparent : null,
      scrolledUnderElevation: apple ? 0 : 2,
      centerTitle: apple ? false : null,
      titleSpacing: apple ? 20 : null,
      titleTextStyle: apple
          ? base.textTheme.titleLarge!.copyWith(
              fontSize: 28,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: 0,
            )
          : null,
    ),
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

class TaktoApp extends StatelessWidget {
  const TaktoApp({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: SystemTheme.mode,
      builder: (context, themeMode, _) => MaterialApp(
        title: 'Takto',
        scrollBehavior: isDesktop ? const DesktopScrollBehavior() : null,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        // The device language if the app has it (de_CH -> de), otherwise English.
        localeResolutionCallback: (locale, supported) =>
            supported.firstWhere((l) => l.languageCode == locale?.languageCode, orElse: () => const Locale('en')),
        builder: (context, child) {
          final l = AppLocalizations.of(context);
          setLocalizations(l);
          // A new language rebuilds every screen, also those that read [t] without a context.
          final screens = KeyedSubtree(
            key: ValueKey(l.localeName),
            child: isDesktop || kIsWeb ? DesktopFrame(child: child!) : child!,
          );
          final settings = AppScope.of(context).settings;
          return ListenableBuilder(
            listenable: settings,
            builder: (context, _) => glassAppearance(look: settings.glassLook, child: screens),
          );
        },
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: themeMode,
        home: HomeShell(initialTab: initialTab),
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0, this.now});

  final int initialTab;

  /// Fixed clock for the favourites previews, so screenshot tests don't depend on the time of day.
  final DateTime? now;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab;

  /// Tabs are built when first opened, so e.g. location is only requested
  /// once the user opens Nearby; afterwards they keep their state.
  late final Set<int> _opened = {widget.initialTab};

  /// The tab before the current one: "Cancel" in the search goes back there.
  late int _previous = widget.initialTab == 2 ? 0 : widget.initialTab;

  late final _pages = [
    FavoritesScreen(now: widget.now),
    const NearbyScreen(),
    SearchScreen(onCancel: () => _select(_previous)),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerPack());
  }

  /// At the first start, offers the offline timetable once. Asked for here, it downloads on any
  /// connection; later updates wait for Wi-Fi.
  Future<void> _offerPack() async {
    final scope = AppScope.of(context);
    final packs = scope.packs, settings = scope.settings;
    if (settings.packOffered || !packs.canDownload || packs.db != null) return;
    // Offline at the first start: ask at a later one, when the download can work.
    final info = packs.available ?? await packs.checkForUpdate();
    if (info == null || !mounted || settings.packOffered || packs.db != null) return;
    settings.packOffered = true;
    final yes = await showAppDialog<bool>(
      context,
      title: t.packOfferTitle,
      content: (c) => Text(t.packOfferBody),
      actions: (c) => [
        dialogAction(c, label: t.later, onPressed: () => Navigator.pop(c, false)),
        dialogAction(
          c,
          label: t.withSize(t.download, (info.size / 1e6).round()),
          primary: true,
          onPressed: () => Navigator.pop(c, true),
        ),
      ],
    );
    if (yes == true) unawaited(packs.install());
  }

  void _select(int i) => setState(() {
    if (i != _tab) _previous = _tab;
    if (_previous == 2) _previous = 0;
    _tab = i;
    _opened.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final tabs = _Tabs(this);
    return splitCapable(context) ? SplitView(tabs: tabs) : tabs;
  }

  Widget _buildTabs(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        // Hidden tabs keep their state but are switched off: no animations, and
        // screens that refresh themselves check TickerMode before fetching.
        children: [
          for (final (i, p) in _pages.indexed)
            TickerMode(enabled: i == _tab, child: _opened.contains(i) ? p : const SizedBox.shrink()),
        ],
      ),
      // iOS: the glass tab bar floats over the content, which scrolls on beneath it.
      extendBody: isApple(context) && glassDrawn,
      bottomNavigationBar: isApple(context)
          ? GlassTabBar(
              current: _tab,
              onTap: _select,
              tabs: [
                GlassTab(icon: CupertinoIcons.star, activeIcon: CupertinoIcons.star_fill, label: t.tabFavorites),
                GlassTab(icon: CupertinoIcons.location, activeIcon: CupertinoIcons.location_fill, label: t.tabNearby),
                GlassTab(icon: CupertinoIcons.search, label: t.tabSearch),
                GlassTab(icon: CupertinoIcons.gear, activeIcon: CupertinoIcons.gear_solid, label: t.tabSettings),
              ],
            )
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _select,
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.star_outline),
                  selectedIcon: const Icon(Icons.star),
                  label: t.tabFavorites,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.near_me_outlined),
                  selectedIcon: const Icon(Icons.near_me),
                  label: t.tabNearby,
                ),
                NavigationDestination(icon: const Icon(Icons.search), label: t.tabSearch),
                NavigationDestination(
                  icon: const Icon(Icons.tune_outlined),
                  selectedIcon: const Icon(Icons.tune),
                  label: t.tabSettings,
                ),
              ],
            ),
    );
  }
}

/// The tabs with their bar. A widget of its own, so that its context is the column it is in.
class _Tabs extends StatelessWidget {
  const _Tabs(this.shell);

  final _HomeShellState shell;

  @override
  Widget build(BuildContext context) => shell._buildTabs(context);
}
