import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import 'departures_screen.dart';
import 'adaptive.dart';
import 'widgets.dart';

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

  Future<DepartureBoard> _preview(Stop s) => _previews.putIfAbsent(
    s.ref,
    () => AppScope.of(context).repository.departures(s, from: widget.now, window: const Duration(hours: 2)),
  );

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
          appBar: AppBar(
            backgroundColor: apple ? groupedBackground(context) : null,
            title: const Text('Favorites'),
            actions: [
              if (favs.length > 1)
                IconButton(
                  tooltip: _editing ? 'Done' : 'Reorder',
                  icon: Icon(_editing ? Icons.check : Icons.swap_vert),
                  onPressed: () => setState(() => _editing = !_editing),
                ),
            ],
          ),
          body: Column(
            children: [
              if (!scope.repository.hasOfflineData) const _OfflineHint(),
              Expanded(
                child: favs.isEmpty
                    ? const EmptyState(
                        icon: Icons.star_outline,
                        text: 'No favorite stops yet.\nOpen a stop and tap the star to add it here.',
                      )
                    : _editing
                    ? ReorderableListView(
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
                      )
                    : RefreshIndicator.adaptive(
                        onRefresh: () async => setState(_previews.clear),
                        child: ListView(
                          children: [
                            for (final (i, s) in favs.indexed)
                              _FavoriteCard(
                                stop: s,
                                preview: i < _maxPreviews ? _preview(s) : null,
                                relative: scope.settings.relativeTime,
                                now: widget.now ?? DateTime.now(),
                              ),
                          ],
                        ),
                      ),
              ),
            ],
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
                  const Icon(Icons.chevron_right),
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
                                      color: d.delayMinutes >= 3 ? theme.colorScheme.error : null,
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
        title: Text(
          kIsWeb ? 'No timetable' : 'Use Wemlin without a connection',
          style: TextStyle(color: cs.onPrimaryContainer),
        ),
        subtitle: Text(
          kIsWeb
              ? 'The timetable could not be reached. Check your connection and reload the page.'
              : 'Download the Swiss timetable (about 30 MB) in Settings.',
          style: TextStyle(color: cs.onPrimaryContainer),
        ),
      ),
    );
  }
}
