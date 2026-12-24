import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../app.dart';
import '../data/stop_timetable.dart';
import '../models.dart';
import 'trip_screen.dart';
import 'adaptive.dart';
import 'glass.dart';
import 'timetable_pdf.dart';
import 'widgets.dart';
import '../l10n/l10n.dart';

/// Departure board of one stop, or its arrivals. Live data refreshes every 30 s.
class DeparturesScreen extends StatefulWidget {
  const DeparturesScreen({super.key, required this.stop, this.now, this.after, this.at, this.arrivals = false});

  final Stop stop;

  /// Opens with the arrivals instead of the departures.
  final bool arrivals;

  /// Departures from a date and time the user chose instead of now.
  final DateTime? at;

  /// Departures from this time on instead of now: when you arrive here later
  /// with a journey, its arrival time at this stop.
  final DateTime? after;

  /// Fixed clock for tests and screenshots.
  final DateTime? now;

  @override
  State<DeparturesScreen> createState() => _DeparturesScreenState();
}

/// Look-ahead windows: 2 h, then the original app's extended 10 h and 24 h.
const _windows = [Duration(hours: 2), Duration(hours: 10), Duration(hours: 24)];

class _DeparturesScreenState extends State<DeparturesScreen> {
  DepartureBoard? _board;
  List<Stop> _around = const [];
  Object? _error;
  bool _loading = false;
  int _window = 0;
  String? _lineFilter;
  Timer? _refresh;
  Timer? _tick;

  DateTime get _now => widget.now ?? DateTime.now();

  bool _fromNow = false;

  late bool _arrivals = widget.arrivals;

  void _showArrivals(bool arrivals) {
    if (arrivals == _arrivals) return;
    setState(() {
      _arrivals = arrivals;
      _board = null; // departures must not stand under "Arrivals" while those load
      _error = null;
      _lineFilter = null;
      _window = 0;
    });
    _load(refresh: _live);
  }

  /// The date and time the user picked; null: now (or the arrival).
  late DateTime? _chosen = widget.at;

  /// The arrival this board starts at, while it is still ahead and no time was
  /// picked; otherwise null.
  DateTime? get _after {
    final a = widget.after;
    return a == null || _chosen != null || _fromNow || !a.isAfter(_now.add(const Duration(minutes: 1))) ? null : a;
  }

  /// Where the board starts: the picked time, the arrival, or null for now.
  DateTime? get _start => _chosen ?? _after;

  Future<void> _pickTime() async {
    final picked = await pickDateTime(context, initial: _start ?? _now, now: _now);
    if (picked == null || !mounted) return;
    setState(() {
      _chosen = picked;
      _window = 0;
    });
    _load();
  }

  void _backToNow() {
    setState(() {
      _chosen = null;
      _fromNow = true;
      _window = 0;
    });
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_board == null && !_loading) {
      // Not during build: the search screen listens to the recents and would rebuild mid-frame.
      final settings = AppScope.of(context).settings;
      WidgetsBinding.instance.addPostFrameCallback((_) => settings.addRecent(widget.stop));
      // A board from now is fetched afresh when opened, not taken from the 30 s cache.
      _load(refresh: _live);
      _loadAround();
      if (widget.now == null) {
        // Repaint relative times every 15 s; refetch live data every 30 s.
        _tick = Timer.periodic(const Duration(seconds: 15), (_) {
          if (_visible) setState(() {});
        });
        _refresh = Timer.periodic(const Duration(seconds: 30), (_) {
          // No API calls while the app is in the background or another screen is on top.
          if (_visible && _board?.source == DataSource.live) _load(quiet: true);
        });
      }
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  /// The board starts now (no picked time, no arrival ahead) on the real clock.
  bool get _live => _start == null && widget.now == null;

  bool get _visible =>
      mounted &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  Future<void> _load({bool quiet = false, bool refresh = false}) async {
    if (!quiet) setState(() => _loading = true);
    final arrivals = _arrivals;
    // Switched meanwhile: this answer belongs to the other board.
    bool current() => mounted && arrivals == _arrivals;
    try {
      final b = await AppScope.of(context).repository.departures(
        widget.stop,
        from: _start ?? widget.now?.subtract(const Duration(minutes: 1)),
        window: _windows[_window],
        refresh: refresh,
        arrivals: arrivals,
      );
      if (current()) {
        setState(() {
          _board = b;
          _error = null;
        });
      }
    } catch (e) {
      if (current()) setState(() => _error = e);
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  /// Stops within walking distance, to change to (bus stop -> station).
  Future<void> _loadAround() async {
    try {
      final stops = await AppScope.of(context).repository.around(widget.stop);
      if (mounted) setState(() => _around = stops.take(8).toList());
    } catch (_) {
      // no nearby stops: the row stays hidden
    }
  }

  void _toggleRelative() {
    final settings = AppScope.of(context).settings;
    settings.relativeTime = !settings.relativeTime;
  }

  void _toggleLine(String line) => setState(() => _lineFilter = _lineFilter == line ? null : line);

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final fav = settings.isFavorite(widget.stop);
        return Scaffold(
          extendBodyBehindAppBar: extendBehindBar(context),
          appBar: AppBar(
            leading: glassBackButton(context),
            leadingWidth: glassLeadingWidth(context),
            centerTitle: isApple(context) ? true : null,
            titleSpacing: isApple(context) ? 0 : null,
            titleTextStyle: pushedTitleStyle(context),
            title: Text(widget.stop.name),
            actions: [
              BarButton(
                tooltip: t.pickTime,
                icon: Icons.event,
                appleIcon: CupertinoIcons.calendar,
                onPressed: _pickTime,
              ),
              BarButton(
                tooltip: fav ? t.removeFavorite : t.addFavorite,
                icon: fav ? Icons.star : Icons.star_outline,
                appleIcon: fav ? CupertinoIcons.star_fill : CupertinoIcons.star,
                onPressed: () => settings.toggleFavorite(widget.stop),
              ),
              const BarEdge(),
            ],
          ),
          body: ScrollEdge(
            bottom: true,
            child: Builder(
              builder: (context) => RefreshIndicator.adaptive(
                // Below the bar, which the list scrolls under on iOS.
                edgeOffset: MediaQuery.paddingOf(context).top,
                onRefresh: () => _load(refresh: true),
                // After an arrival, clock times: "3'" would read as from now.
                child: _body(context, settings.relativeTime && _start == null),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _body(BuildContext context, bool relative) {
    final b = _board;
    final mode = _ModeSwitch(arrivals: _arrivals, onChanged: _showArrivals);
    if (b == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _TopRow(mode: mode),
          const SizedBox(height: 160),
          if (_error != null)
            EmptyState(icon: Icons.error_outline, text: '$_error')
          else
            const Center(child: CircularProgressIndicator.adaptive()),
        ],
      );
    }
    final lines = <String, Departure>{for (final d in b.departures) d.line: d};
    final deps = _lineFilter == null ? b.departures : b.departures.where((d) => d.line == _lineFilter).toList();
    final now = _now;
    final hours = _windows[_window].inHours;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        _TopRow(mode: mode, live: b.source == DataSource.live),
        if (b.source != DataSource.live) SourceBanner(source: b.source, reason: b.onlineError),
        if (_start case final start?)
          _StartBar(
            text: _chosen == null
                ? t.afterArrival(formatClock(start))
                : _arrivals
                ? t.arrivalsAt(formatDayTime(start, now))
                : t.departuresAt(formatDayTime(start, now)),
            icon: _chosen != null ? Icons.event : Icons.login,
            onFromNow: _backToNow,
            onChange: _pickTime,
          ),
        if (_around.isNotEmpty) _AroundRow(stops: _around, at: _chosen, after: _after, arrivals: _arrivals),
        for (final s in b.situations) SituationCard(situation: s),
        if (lines.length > 1)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                for (final e in lines.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Opacity(
                      opacity: _lineFilter == null || _lineFilter == e.key ? 1 : 0.35,
                      child: InkWell(
                        onTap: () => _toggleLine(e.key),
                        child: LineBadge(
                          line: e.key,
                          mode: e.value.mode,
                          operator: e.value.operator,
                          at: widget.stop,
                          compact: true,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        // One line picked, or the only one here: its timetable to print or send.
        if (!_arrivals && (_lineFilter ?? (lines.length == 1 ? lines.keys.first : null)) != null)
          _PdfButton(stop: widget.stop, line: _lineFilter ?? lines.keys.first, now: now, day: _chosen ?? now),
        if (_loading) const LoadingHint(),
        if (deps.isEmpty && b.source != DataSource.none)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_arrivals ? t.noArrivalsHours(hours) : t.noDeparturesHours(hours), textAlign: TextAlign.center),
          ),
        for (final (i, d) in deps.indexed) ...[
          if (i > 0 && !_sameDay(deps[i - 1].planned, d.planned)) _DayDivider(day: d.planned),
          DepartureTile(
            d: d,
            at: widget.stop,
            relative: relative,
            now: now,
            onLineTap: () => _toggleLine(d.line),
            // Tap a time: minutes <-> clock times. From a picked time or an arrival
            // it is always clock times ("3'" would read as from now).
            onTimeTap: _start == null ? _toggleRelative : null,
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TripScreen(departure: d, from: widget.stop),
                ),
              );
              // Back from the journey: the board from now is fetched afresh, the list kept meanwhile.
              if (mounted && _live) _load(quiet: true, refresh: true);
            },
          ),
        ],
        if (_window < _windows.length - 1 && b.source != DataSource.none)
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.expand_more),
              label: Text(t.showNextHours(_windows[_window + 1].inHours)),
              onPressed: () {
                setState(() => _window++);
                _load();
              },
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Hands over a finished PDF: the system's share sheet, a download in the browser. Replaced in tests.
Future<void> Function(Uint8List bytes, String name, Rect? from) sharePdf = (bytes, name, from) =>
    Printing.sharePdf(bytes: bytes, filename: name, bounds: from);

/// "Timetable as PDF": asks for the direction if there are several, then shares the page.
class _PdfButton extends StatefulWidget {
  const _PdfButton({required this.stop, required this.line, required this.now, required this.day});

  final Stop stop;
  final String line;
  final DateTime now;

  /// The timetable valid from this day on: with a picked date, next semester's for example.
  final DateTime day;

  @override
  State<_PdfButton> createState() => _PdfButtonState();
}

class _PdfButtonState extends State<_PdfButton> {
  bool _busy = false;

  Future<void> _export() async {
    final repo = AppScope.of(context).repository;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final from = DateTime(widget.day.year, widget.day.month, widget.day.day);
      final tables = [
        for (final d in await repo.lineDirections(widget.stop, widget.line))
          if (StopTimetable.of(d, from) case final tt? when tt.hours.isNotEmpty) tt,
      ];
      if (!mounted) return;
      if (tables.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(t.noTimetableForLine)));
        return;
      }
      final names = [for (final tt in tables) tt.direction.destination];
      final tt = tables.length == 1
          ? tables.single
          : await pickOne(
              context,
              title: t.chooseDirection,
              options: {
                for (final tt in tables)
                  // Two ways to the same place (a loop line): the next stop tells them apart.
                  tt: names.where((n) => n == tt.direction.destination).length == 1
                      ? t.towards(tt.direction.destination)
                      : t.towardsVia(tt.direction.destination, tt.direction.route[1].$1.name),
              },
            );
      if (tt == null || !mounted) return;
      // On an iPad the share sheet points at the button.
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
      final lines = await repo.linesAt([for (final (stop, _) in tt.direction.route) stop]);
      final pdf = await timetablePdf(
        tt,
        created: widget.now,
        lines: {for (final MapEntry(:key, :value) in lines.entries) key: value.length},
      );
      await sharePdf(pdf, timetableFileName(tt.direction), origin);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: TextButton.icon(
        onPressed: _busy ? null : _export,
        icon: _busy
            ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator.adaptive(strokeWidth: 2))
            : Icon(pickIcon(context, Icons.picture_as_pdf_outlined, CupertinoIcons.share), size: 18),
        label: Text(t.timetableAsPdf),
      ),
    ),
  );
}

/// "Live" on the left, the departures/arrivals switch on the right, always in the same place.
class _TopRow extends StatelessWidget {
  const _TopRow({required this.mode, this.live = false});

  final Widget mode;
  final bool live;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: live ? const SourceBanner(source: DataSource.live) : const SizedBox()),
      Flexible(
        flex: 2,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 4, 16, 4),
          child: Align(
            alignment: Alignment.centerRight,
            // Large text sizes on a narrow phone.
            child: FittedBox(fit: BoxFit.scaleDown, child: mode),
          ),
        ),
      ),
    ],
  );
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.arrivals, required this.onChanged});

  final bool arrivals;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    if (isApple(context)) {
      Widget label(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(text, style: Theme.of(context).textTheme.labelLarge),
      );
      return CupertinoSlidingSegmentedControl<bool>(
        groupValue: arrivals,
        onValueChanged: (v) => onChanged(v ?? false),
        children: {false: label(t.departures), true: label(t.arrivals)},
      );
    }
    return SegmentedButton<bool>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(value: false, label: Text(t.departures)),
        ButtonSegment(value: true, label: Text(t.arrivals)),
      ],
      selected: {arrivals},
      onSelectionChanged: (s) => onChanged(s.single),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        // "Samstag, 13. Dezember", "samedi 13 décembre", "sabato 13 dicembre", "Saturday, December 13"
        DateFormat.MMMMEEEEd(t.localeName).format(day),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// Nearby stops as chips: tap one to see its departures instead.
class _AroundRow extends StatelessWidget {
  const _AroundRow({required this.stops, this.at, this.after, this.arrivals = false});

  final List<Stop> stops;

  /// Passed on, so changing to a nearby stop keeps the picked time.
  final DateTime? at;

  /// Passed on, so changing to a nearby stop keeps the arrival time.
  final DateTime? after;

  /// Passed on, so changing to a nearby stop keeps showing arrivals.
  final bool arrivals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Icon(Icons.transfer_within_a_station, size: 20, color: theme.colorScheme.outline),
          ),
          for (final s in stops)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(s.distance == null ? s.name : '${s.name} · ${formatDistance(s.distance!)}'),
                tooltip: t.departuresFrom(s.name),
                // Replaces this board, so going back returns to where you came from.
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => DeparturesScreen(stop: s, at: at, after: after, arrivals: arrivals),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Where the board starts when not now: "Departures from Mon 14 Dec, 08:15" or
/// "After your arrival at 14:32"; tap to pick another time, or back to now.
class _StartBar extends StatelessWidget {
  const _StartBar({required this.text, required this.icon, required this.onFromNow, required this.onChange});

  final String text;
  final IconData icon;
  final VoidCallback onFromNow;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(12)),
              onTap: onChange,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: cs.onPrimaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        text,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: cs.onPrimaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TextButton(onPressed: onFromNow, child: Text(t.fromNow)),
          ),
        ],
      ),
    );
  }
}
