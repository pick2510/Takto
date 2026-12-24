import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../data/formation.dart';
import '../data/repository.dart' show TransitRepository;
import '../models.dart';
import 'departures_screen.dart';
import 'widgets.dart';
import 'adaptive.dart';
import 'glass.dart';
import 'formation_view.dart';
import 'train_features.dart';
import '../l10n/l10n.dart';

/// All stops of one journey, drawn as a "pearl chain" like the original app.
class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.departure, required this.from, this.now});

  final Departure departure;
  final Stop from;

  /// Fixed clock for tests and screenshots.
  final DateTime? now;

  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  Future<TripDetails>? _trip;

  /// The train's coaches, once loaded; [Formation.none] for other vehicles.
  Formation _formation = Formation.none;

  /// Lines to change to at each stop (offline timetable); filled in once the journey is there.
  Map<String, List<StopLine>> _lines = const {};
  final _currentKey = GlobalKey();
  bool _scrolled = false;

  /// Brings the stop the user departs from into view once the list is laid out.
  void _scrollToCurrent() {
    if (_scrolled) return;
    _scrolled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _currentKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.25);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_trip == null) {
      final repo = AppScope.of(context).repository;
      _trip = repo.trip(widget.departure, at: widget.from);
      _loadFormation(repo);
      _loadLines();
    }
  }

  Future<void> _loadFormation(TransitRepository repo) async {
    final f = await repo.formation(widget.departure);
    if (mounted && FormationCard.hasContent(f)) setState(() => _formation = f);
  }

  Future<void> _loadLines() async {
    final repo = AppScope.of(context).repository;
    try {
      final trip = await _trip!;
      final lines = await repo.linesAt([for (final c in trip.calls) c.stop]);
      if (mounted && lines.isNotEmpty) setState(() => _lines = lines);
    } catch (_) {
      // Without them the journey is still complete.
    }
  }

  /// The lines at [stop] other than the one being ridden.
  List<StopLine> _connections(Stop stop) {
    final d = widget.departure;
    return [
      for (final l in _lines[stop.ref] ?? const <StopLine>[])
        if (!(l.line == d.line && l.mode == d.mode)) l,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.departure;
    return Scaffold(
      extendBodyBehindAppBar: extendBehindBar(context),
      appBar: AppBar(
        leading: glassBackButton(context),
        leadingWidth: glassLeadingWidth(context),
        titleSpacing: isApple(context) ? 0 : null,
        titleTextStyle: pushedTitleStyle(context),
        title: Row(
          children: [
            LineBadge(line: d.line, mode: d.mode, operator: d.operator, at: widget.from, compact: true),
            const SizedBox(width: 10),
            Expanded(child: Text(d.destination, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: ScrollEdge(
        bottom: true,
        child: FutureBuilder<TripDetails>(
          future: _trip,
          builder: (context, snap) {
            if (snap.hasError) return EmptyState(icon: Icons.error_outline, text: '${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator.adaptive());
            final trip = snap.data!;
            if (trip.calls.isEmpty) {
              return EmptyState(icon: Icons.route, text: t.tripUnavailable);
            }
            final here = trip.calls.indexWhere((c) => c.stop.ref == widget.from.ref || c.stop.name == widget.from.name);
            if (here > 0) _scrollToCurrent();
            // A journey has at most a few dozen stops: build them all, so the
            // current one can be scrolled to.
            // Unlike a ListView, it does not keep clear of the bar by itself.
            final pad = MediaQuery.paddingOf(context);
            return SingleChildScrollView(
              padding: EdgeInsets.only(top: pad.top, bottom: pad.bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Loaded online is not yet live: without a forecast for this run, the dot would mislead.
                  if (trip.source != DataSource.live || trip.calls.any((c) => c.estimated != null || c.cancelled))
                    SourceBanner(source: trip.source),
                  for (final s in trip.situations) SituationCard(situation: s),
                  // Where you stand on the platform: above the stops, not below a long journey.
                  if (FormationCard.hasContent(_formation))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FormationCard(formation: _formation, stopRef: widget.from.ref),
                    ),
                  for (final (i, c) in trip.calls.indexed)
                    _PearlRow(
                      mode: widget.departure.mode,
                      key: i == here ? _currentKey : null,
                      call: c,
                      lines: _connections(c.stop),
                      first: i == 0,
                      last: i == trip.calls.length - 1,
                      passed: here >= 0 && i < here,
                      current: i == here,
                      // A stop still ahead opens with the departures after you get there.
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              DeparturesScreen(stop: c.stop, now: widget.now, after: i > here ? _arrival(c) : null),
                        ),
                      ),
                    ),
                  if (trip.continuesAs case final next?)
                    _ContinuesRow(
                      next: next,
                      at: trip.calls.last.stop,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TripScreen(departure: next, from: trip.calls.last.stop, now: widget.now),
                        ),
                      ),
                    ),
                  if (OnBoardCard.hasContent(widget.departure)) ...[
                    const SizedBox(height: 12),
                    OnBoardCard(departure: widget.departure),
                  ],
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PearlRow extends StatelessWidget {
  const _PearlRow({
    super.key,
    required this.call,
    required this.mode,
    this.lines = const [],
    required this.first,
    required this.last,
    required this.passed,
    required this.current,
    this.onTap,
  });

  final TripCall call;
  final List<StopLine> lines;

  /// Of the vehicle: trains stop at a platform, trams and buses at a bay.
  final TransportMode mode;
  final bool first, last, passed, current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final lineColor = passed ? cs.outlineVariant : cs.primary;
    final planned = call.planned;
    final delay = _delay(call);
    final muted = passed ? cs.outline : null;
    final nameStyle = theme.textTheme.bodyLarge?.copyWith(
      color: muted,
      fontWeight: current || first || last ? FontWeight.w700 : null,
      decoration: call.cancelled ? TextDecoration.lineThrough : null,
    );
    // The dot sits on the middle of the first text line, whatever the font and
    // the system text size make that line's height.
    const top = 10.0;
    final lineHeight = (TextPainter(
      text: TextSpan(text: call.stop.name, style: nameStyle),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout()).height;
    final centre = top + lineHeight / 2;
    final dot = current ? 18.0 : 14.0;

    return InkWell(
      onTap: onTap,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 64,
              child: Padding(
                padding: const EdgeInsets.only(top: top, right: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (planned != null)
                      Text(
                        formatClock(planned),
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: muted,
                          fontWeight: current ? FontWeight.w700 : null,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    if (delay > 0)
                      Text(
                        '+$delay',
                        style: theme.textTheme.labelSmall?.copyWith(color: delay >= 3 ? lateRed(context) : cs.primary),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              width: 28,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: first ? centre : 0,
                    bottom: last ? null : 0,
                    height: last ? centre : null,
                    child: Container(width: 4, color: lineColor),
                  ),
                  Positioned(
                    top: centre - dot / 2,
                    child: Container(
                      width: dot,
                      height: dot,
                      decoration: BoxDecoration(
                        color: current || first || last ? lineColor : cs.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: lineColor, width: 3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(8, top, lines.isEmpty ? 16 : 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(call.stop.name, style: nameStyle),
                    if (call.quay != null)
                      Text(quayLabel(mode, call.quay!), style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                  ],
                ),
              ),
            ),
            if (lines.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, top + 2, 16, 10),
                child: Opacity(
                  opacity: passed ? 0.5 : 1,
                  child: LineBadges(lines: lines, at: call.stop),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Below the last stop: the line the vehicle goes on as while you stay seated. Opens that journey.
class _ContinuesRow extends StatelessWidget {
  const _ContinuesRow({required this.next, required this.at, required this.onTap});

  final Departure next;
  final Stop at;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyLarge;
    // The sentence with the line's badge in the place of its number, wherever the language puts it.
    const mark = '\u0000';
    final parts = t.continuesAs(mark, next.destination).split(mark);
    return Semantics(
      button: true,
      label: '${formatClock(next.planned)} ${t.continuesAs(next.line, next.destination)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 64,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatClock(next.planned),
                        style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      if (next.delayMinutes > 0)
                        Text(
                          '+${next.delayMinutes}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: next.delayMinutes >= 3 ? lateRed(context) : cs.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 28,
                child: Icon(
                  pickIcon(context, Icons.arrow_downward, CupertinoIcons.arrow_down),
                  size: 20,
                  color: cs.primary,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: parts.first),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          // On its own, the badge would take the whole line.
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LineBadge(
                                line: next.line,
                                mode: next.mode,
                                operator: next.operator,
                                at: at,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                        TextSpan(text: parts.last),
                      ],
                    ),
                    style: style,
                  ),
                ),
              ),
              Padding(padding: const EdgeInsets.only(left: 8, right: 16), child: chevron(context)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Minutes late at [c]; 0 when on time or unknown.
int _delay(TripCall c) {
  final planned = c.planned, est = c.estimated;
  return planned != null && est != null ? est.difference(planned).inMinutes : 0;
}

/// When the vehicle gets to [c]: the live arrival if there is one, else the timetable.
DateTime? _arrival(TripCall c) => c.estimatedArrival ?? c.plannedArrival ?? c.estimated ?? c.planned;
