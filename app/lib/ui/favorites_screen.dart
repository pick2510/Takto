import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import 'departures_screen.dart';
import 'adaptive.dart';
import 'glass.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Favorite stops (reorderable), each with a preview of its next departures.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key, this.now});

  final DateTime? now;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  final Map<String, Future<DepartureBoard>> _previews = {};
  bool _editing = false;

  /// Previews use one API request each; only the first few stops get one.
  static const _maxPreviews = 8;

  Future<DepartureBoard> _preview(Stop s) => _previews.putIfAbsent(s.ref, () {
    _ticksSinceFetch = 0;
    return AppScope.of(context).repository.departures(s, from: widget.now, window: const Duration(hours: 2));
  });

  /// 15-second ticks since the previews were fetched; they keep counting in the background.
  int _ticksSinceFetch = 0;
  Timer? _tick;
  AppLifecycleListener? _lifecycle;

  /// Like the departure board: minutes repaint every 15 s, the previews are
  /// fetched again every 30 s (the repository's live cache), but only while
  /// this tab is on screen and the app is in the foreground.
  static const _refreshAfterTicks = 2;

  @override
  void initState() {
    super.initState();
    if (widget.now != null) return; // fixed clock in tests
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      _ticksSinceFetch++;
      _update();
    });
    _lifecycle = AppLifecycleListener(onResume: _update);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Called when the tab becomes visible again (TickerMode changes).
    if (widget.now == null) WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    _tick?.cancel();
    _lifecycle?.dispose();
    super.dispose();
  }

  bool get _visible =>
      mounted &&
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  void _update() {
    if (!_visible) return;
    setState(() {
      // The old preview stays on screen until the new one arrives (FutureBuilder keeps its data).
      if (_ticksSinceFetch >= _refreshAfterTicks) _previews.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.settings, scope.packs]),
      builder: (context, _) {
        final favs = scope.settings.favorites;
        final apple = isApple(context);
        return Scaffold(
          // iOS: white rounded groups on grey, like the system apps.
          backgroundColor: apple ? groupedBackground(context) : null,
          extendBodyBehindAppBar: extendBehindBar(context),
          appBar: AppBar(
            title: Text(t.tabFavorites),
            actions: [
              if (favs.length > 1)
                BarButton(
                  tooltip: _editing ? t.done : t.reorder,
                  icon: _editing ? Icons.check : Icons.swap_vert,
                  appleIcon: _editing ? CupertinoIcons.checkmark_alt : CupertinoIcons.arrow_up_arrow_down,
                  onPressed: () => setState(() => _editing = !_editing),
                ),
              const BarEdge(),
            ],
          ),
          body: ScrollEdge(
            bottom: true,
            child: Builder(
              builder: (context) {
                final hint = scope.repository.hasOfflineData ? null : const _OfflineHint();
                // The lists start below the bar and end above the tab bar, which they scroll under on iOS.
                final pad = MediaQuery.paddingOf(context);
                if (favs.isEmpty) {
                  return SafeArea(
                    child: Column(
                      children: [
                        ?hint,
                        Expanded(
                          child: EmptyState(icon: Icons.star_outline, text: t.noFavorites),
                        ),
                      ],
                    ),
                  );
                }
                if (_editing) {
                  return ReorderableListView(
                    padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
                    header: hint,
                    onReorderItem: scope.settings.reorderFavorite,
                    children: [
                      for (final s in favs)
                        ListTile(
                          key: ValueKey(s.ref),
                          leading: const Icon(Icons.drag_handle),
                          title: Text(s.name),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => scope.settings.toggleFavorite(s),
                          ),
                        ),
                    ],
                  );
                }
                return RefreshIndicator.adaptive(
                  edgeOffset: pad.top,
                  onRefresh: () async => setState(_previews.clear),
                  child: ListView(
                    children: [
                      ?hint,
                      for (final (i, s) in favs.indexed)
                        _FavoriteCard(
                          stop: s,
                          preview: i < _maxPreviews ? _preview(s) : null,
                          relative: scope.settings.relativeTime,
                          now: widget.now ?? DateTime.now(),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _FavoriteCard extends StatelessWidget {
  const _FavoriteCard({required this.stop, required this.preview, required this.relative, required this.now});

  final Stop stop;
  final Future<DepartureBoard>? preview;
  final bool relative;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final apple = isApple(context);
    final margin = EdgeInsets.fromLTRB(apple ? 16 : 12, 6, apple ? 16 : 12, 6);
    return Card(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      color: apple ? groupColor(context) : theme.colorScheme.surface,
      shape: apple
          ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeparturesScreen(stop: stop))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(stop.name, style: theme.textTheme.titleMedium)),
                  chevron(context) ?? const Icon(Icons.chevron_right),
                ],
              ),
              if (preview != null)
                FutureBuilder<DepartureBoard>(
                  future: preview,
                  builder: (context, snap) {
                    final deps = snap.data?.departures.take(3).toList() ?? const <Departure>[];
                    if (!snap.hasData) {
                      return const Padding(padding: EdgeInsets.only(top: 8), child: LoadingHint());
                    }
                    if (deps.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        children: [
                          for (final d in deps)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  LineBadge(line: d.line, mode: d.mode, operator: d.operator, at: stop, compact: true),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(d.destination, maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  Text(
                                    relative ? formatRelative(d.effective, now) : formatClock(d.effective),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: d.delayMinutes >= 3 ? lateRed(context) : null,
                                      decoration: d.cancelled ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (snap.data!.source == DataSource.offline)
                            Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'timetable',
                                style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.outline),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineHint extends StatelessWidget {
  const _OfflineHint();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card.filled(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: cs.primaryContainer,
      child: ListTile(
        leading: Icon(Icons.download_for_offline_outlined, color: cs.onPrimaryContainer),
        title: Text(kIsWeb ? t.noTimetable : t.useOffline, style: TextStyle(color: cs.onPrimaryContainer)),
        subtitle: Text(
          kIsWeb ? t.webTimetableUnreachable : t.downloadSwissTimetable,
          style: TextStyle(color: cs.onPrimaryContainer),
        ),
      ),
    );
  }
}
