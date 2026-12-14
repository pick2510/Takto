import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../models.dart';
import 'departures_screen.dart';
import 'widgets.dart';
import 'adaptive.dart';
import 'glass.dart';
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
      _trip = AppScope.of(context).repository.trip(widget.departure, at: widget.from);
      _loadLines();
    }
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
      body: FutureBuilder<TripDetails>(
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
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SourceBanner(source: trip.source),
                for (final s in trip.situations) SituationCard(situation: s),
                for (final (i, c) in trip.calls.indexed)
                  _PearlRow(
                    mode: widget.departure.mode,
                    // The delay only where it changes (and where you are), not on every stop.
                    showDelay: i == 0 || i == here || _delay(c) != _delay(trip.calls[i - 1]),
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
                const SizedBox(height: 24),
              ],
            ),
          );
        },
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
    this.showDelay = true,
    this.onTap,
  });

  final TripCall call;
  final List<StopLine> lines;

  /// Of the vehicle: trains stop at a platform, trams and buses at a bay.
  final TransportMode mode;
  final bool showDelay;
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
                    if (delay > 0 && showDelay)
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
                  child: _Connections(lines: lines, at: call.stop),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The lines to change to at a stop, as compact badges at most two rows high.
class _Connections extends StatelessWidget {
  const _Connections({required this.lines, required this.at});

  final List<StopLine> lines;
  final Stop at;

  /// About two rows of three: more would push the stop name into a narrow column.
  static const _max = 6;

  @override
  Widget build(BuildContext context) {
    final shown = lines.length > _max ? lines.take(_max - 1) : lines;
    // A fixed width, not a maximum: the row sizes itself from intrinsic heights, and the stop name
    // must be measured at the width it is laid out at, or a wrapped name overflows.
    return SizedBox(
      width: 116,
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center, // bus badges carry a border and are taller
        spacing: 4,
        runSpacing: 4,
        children: [
          // LineBadge centres its text and so takes all the width it is offered: size it to its content.
          for (final l in shown)
            IntrinsicWidth(
              child: LineBadge(line: l.line, mode: l.mode, operator: l.operator, at: at, compact: true),
            ),
          if (lines.length > _max)
            Semantics(
              label: t.moreLines(lines.length - shown.length),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('…', style: Theme.of(context).textTheme.labelLarge),
                ),
              ),
            ),
        ],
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
