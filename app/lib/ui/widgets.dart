import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import 'adaptive.dart';
import 'train_features.dart';
import '../l10n/l10n.dart';

/// Late departures in a signal red: the theme's error colour, derived from the blue seed, is too
/// muted to catch the eye on a board. Both shades stay above 4.5:1 contrast on the surface.
Color lateRed(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFF453A) : const Color(0xFFD70015);

// ---------------------------------------------------------------- line badge

typedef BadgeColors = (Color, Color, Color?);

/// Official line colours (pipeline/make_line_colors.py), by operator id and
/// line name. S-Bahn colours belong to a region (SBB runs an S3 in Zürich,
/// Basel and Bern), chosen by where the stop is. Loaded once at startup;
/// empty in widget tests.
class LineColors {
  LineColors._(this._operators, this._lines, this._names, this._regions);

  static LineColors current = LineColors._(const {}, const {}, const {}, const {});

  /// Operators with one colour for all lines (PostAuto: yellow).
  final Map<String, BadgeColors> _operators;

  final Map<String, Map<String, List<(BadgeColors, String?)>>> _lines;
  final Map<String, String> _names;
  final Map<String, List<double>> _regions;

  static LineColors fromJson(Map<String, Object?> j) {
    Color c(Object? hex) => Color(0xFF000000 | int.parse(hex as String, radix: 16));
    return LineColors._(
      {
        for (final MapEntry(key: op, value: e) in ((j['operators'] as Map<String, Object?>?) ?? const {}).entries)
          op: (c((e as List)[0]), c(e[1]), e[2] == null ? null : c(e[2])),
      },
      {
        for (final MapEntry(key: op, value: lines) in (j['lines'] as Map<String, Object?>).entries)
          op: {
            for (final MapEntry(key: line, value: entries) in (lines as Map<String, Object?>).entries)
              line: [
                for (final e in (entries as List).cast<List>())
                  ((c(e[0]), c(e[1]), e[2] == null ? null : c(e[2])), e[3] as String?),
              ],
          },
      },
      (j['names'] as Map<String, Object?>).cast<String, String>(),
      {
        for (final MapEntry(:key, :value) in ((j['regions'] as Map<String, Object?>?) ?? const {}).entries)
          key: (value as List).cast<num>().map((n) => n.toDouble()).toList(),
      },
    );
  }

  static Future<void> load(AssetBundle bundle) async {
    try {
      current = fromJson(jsonDecode(await bundle.loadString('assets/line_colors.json')) as Map<String, Object?>);
    } catch (_) {
      // no colours: neutral badges
    }
  }

  /// (background, text, border) of [line], if the operator publishes colours.
  /// [operator] is an id ("849") or an agency name; [at] is the stop the
  /// departure is shown for, which picks among regional colours.
  BadgeColors? of(String line, String? operator, {Stop? at}) {
    if (operator == null) return null;
    final id = _lines.containsKey(operator) || _operators.containsKey(operator) ? operator : _names[operator];
    final all = _operators[id];
    if (all != null) return all;
    final entries = _lines[id]?[line];
    if (entries == null) return null;
    final (lat, lon) = (at?.lat, at?.lon);
    BadgeColors? best;
    var bestDistance = double.infinity;
    for (final (colors, region) in entries) {
      final box = region == null ? null : _regions[region];
      if (box == null || lat == null || lon == null) continue;
      if (lat < box[0] || lat > box[2] || lon < box[1] || lon > box[3]) continue;
      final d = math.pow(lat - (box[0] + box[2]) / 2, 2) + math.pow(lon - (box[1] + box[3]) / 2, 2);
      if (d < bestDistance) (best, bestDistance) = (colors, d.toDouble());
    }
    return best ?? entries.where((e) => e.$2 == null).firstOrNull?.$1;
  }
}

class LineBadge extends StatelessWidget {
  const LineBadge({super.key, required this.line, required this.mode, this.operator, this.at, this.compact = false});

  final String line;
  final TransportMode mode;
  final String? operator;

  /// The stop the badge is shown for: picks regional (S-Bahn) colours.
  final Stop? at;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Lines without published colours get a neutral badge rather than an
    // invented colour that could be mistaken for the real one.
    final (bg, fg, border) =
        LineColors.current.of(line, operator, at: at) ??
        switch (mode) {
          TransportMode.train => (const Color(0xFFEB0000), Colors.white, null),
          TransportMode.suburban => (Colors.white, Colors.black, Colors.black),
          TransportMode.tram => (const Color(0xFF37474F), Colors.white, null),
          TransportMode.bus => (Colors.white, const Color(0xFF37474F), const Color(0xFF37474F)),
          TransportMode.metro => (const Color(0xFF37474F), Colors.white, null),
          TransportMode.ship => (const Color(0xFF0277BD), Colors.white, null),
          TransportMode.cableway => (const Color(0xFF546E7A), Colors.white, null),
          TransportMode.other => (const Color(0xFF616161), Colors.white, null),
        };
    return Container(
      constraints: BoxConstraints(minWidth: compact ? 32 : 44),
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 2 : 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(mode == TransportMode.bus ? 12 : 4),
        border: border == null ? null : Border.all(color: border, width: 2),
      ),
      alignment: Alignment.center,
      child: Text(
        line,
        maxLines: 1,
        style: textStyle(compact: compact).copyWith(color: fg),
      ),
    );
  }

  static TextStyle textStyle({required bool compact}) =>
      TextStyle(fontWeight: FontWeight.w800, fontSize: compact ? 12 : 15, height: 1.1);
}

IconData modeIcon(TransportMode m) => switch (m) {
  TransportMode.train || TransportMode.suburban => Icons.train,
  TransportMode.tram => Icons.tram,
  TransportMode.bus => Icons.directions_bus,
  TransportMode.metro => Icons.subway,
  TransportMode.ship => Icons.directions_boat,
  TransportMode.cableway => Icons.airline_seat_recline_normal,
  TransportMode.other => Icons.commute,
};

// ---------------------------------------------------------------- time

final _hm = DateFormat('HH:mm');

String formatClock(DateTime time) => _hm.format(time);

/// "08:15" today, otherwise with the day: "Mon, 14 Dec 08:15" (in the app's language).
String formatDayTime(DateTime time, DateTime now) {
  final sameDay = time.year == now.year && time.month == now.month && time.day == now.day;
  return sameDay ? formatClock(time) : '${DateFormat.MMMEd(t.localeName).format(time)} ${formatClock(time)}';
}

/// "now", "3'", "58'", then the clock time beyond an hour.
String formatRelative(DateTime time, DateTime now, {bool arrival = false}) {
  final m = time.difference(now).inSeconds / 60;
  if (m < 0.5) return arrival ? t.nowArriving : t.now;
  if (m < 60) return "${m.round()}'";
  return _hm.format(time);
}

/// "Gl. 7" for trains and the metro, "Kante B" for trams, buses and boats.
String quayLabel(TransportMode mode, String quay) => switch (mode) {
  TransportMode.train || TransportMode.suburban || TransportMode.metro => t.platform(quay),
  _ => t.bay(quay),
};

String formatDistance(double m) => m < 1000 ? '${m.round()} m' : '${(m / 1000).toStringAsFixed(1)} km';

// ---------------------------------------------------------------- departure tile

class DepartureTile extends StatelessWidget {
  const DepartureTile({
    super.key,
    required this.d,
    required this.relative,
    required this.now,
    this.onTap,
    this.onLineTap,
    this.onTimeTap,
    this.at,
  });

  /// Tapping the time switches between minutes and clock times (null: the
  /// time belongs to the row's tap).
  final VoidCallback? onTimeTap;

  final Departure d;
  final bool relative;
  final DateTime now;

  /// The stop of the board, for regional line colours.
  final Stop? at;
  final VoidCallback? onTap;
  final VoidCallback? onLineTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final delay = d.delayMinutes;
    final late = delay >= 3;
    final strike = d.cancelled ? TextDecoration.lineThrough : null;
    final timeText = relative ? formatRelative(d.effective, now, arrival: d.arrival) : formatClock(d.planned);

    final sub = <InlineSpan>[];
    if (d.quay != null) {
      sub.add(
        TextSpan(
          text: quayLabel(d.mode, d.quay!),
          style: d.quayChanged
              ? TextStyle(color: cs.onErrorContainer, backgroundColor: cs.errorContainer, fontWeight: FontWeight.w700)
              : null,
        ),
      );
    }
    final features = d.cancelled ? const <InlineSpan>[] : featureSpans(d);
    if (features.isNotEmpty) {
      if (sub.isNotEmpty) sub.add(const TextSpan(text: '   '));
      sub.addAll(features);
    }
    if (d.cancelled) {
      if (sub.isNotEmpty) sub.add(const TextSpan(text: '  ·  '));
      sub.add(
        TextSpan(
          text: t.cancelled,
          style: TextStyle(color: cs.error, fontWeight: FontWeight.w700),
        ),
      );
    }
    if (d.situations.isNotEmpty) {
      if (sub.isNotEmpty) sub.add(const TextSpan(text: '  ·  '));
      sub.add(
        TextSpan(
          text: d.situations.first.summary,
          style: TextStyle(color: cs.tertiary),
        ),
      );
    }

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            GestureDetector(
              onTap: onLineTap,
              child: LineBadge(line: d.line, mode: d.mode, operator: d.operator, at: at),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.arrival ? t.arrivalFrom(d.origin ?? '') : d.destination,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(fontSize: 18, decoration: strike),
                  ),
                  if (sub.isNotEmpty)
                    Text.rich(
                      TextSpan(children: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _TimeTapTarget(
              onTap: onTimeTap,
              hint: relative ? t.showClockTimes : t.showMinutes,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    timeText,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      decoration: strike,
                      color: late ? lateRed(context) : null,
                    ),
                  ),
                  if (!relative && delay > 0)
                    Text(
                      '+$delay',
                      style: theme.textTheme.labelMedium?.copyWith(color: late ? lateRed(context) : cs.primary),
                    )
                  else if (relative && delay > 0)
                    Text(
                      '${formatClock(d.planned)} +$delay',
                      style: theme.textTheme.labelSmall?.copyWith(color: late ? lateRed(context) : cs.primary),
                    )
                  else if (d.realtime && d.estimated != null)
                    Icon(Icons.sensors, size: 14, color: cs.primary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- banners

/// Shows whether data is live or from the offline timetable.
class SourceBanner extends StatelessWidget {
  const SourceBanner({super.key, required this.source, this.reason});

  final DataSource source;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (source == DataSource.live) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: Colors.green.shade600, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(t.live, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelMedium),
            ),
          ],
        ),
      );
    }
    final text = source == DataSource.offline
        ? '${t.offlineNoRealtime}${reason == null ? '' : '\n$reason'}'
        : '${t.noData} ${reason ?? ''}\n${t.downloadOfflineInSettings}';
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: cs.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 20, color: cs.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(color: cs.onSecondaryContainer)),
          ),
        ],
      ),
    );
  }
}

class SituationCard extends StatelessWidget {
  const SituationCard({super.key, required this.situation});

  final Situation situation;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bg = situation.severe ? cs.errorContainer : cs.tertiaryContainer;
    final fg = situation.severe ? cs.onErrorContainer : cs.onTertiaryContainer;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            leading: Icon(Icons.warning_amber_rounded, color: fg),
            title: Text(
              situation.summary,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
            ),
            iconColor: fg,
            collapsedIconColor: fg,
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [if (situation.detail != null) Text(situation.detail!, style: TextStyle(color: fg))],
          ),
        ),
      ),
    );
  }
}

/// The lines departing from a stop, as compact badges at most two rows high, right-aligned:
/// beside the stop name in the journey view and in search results.
class LineBadges extends StatelessWidget {
  const LineBadges({super.key, required this.lines, required this.at});

  final List<StopLine> lines;
  final Stop at;

  static const _width = 116.0, _gap = 4.0, _rows = 2;

  /// How many of the lines fit in two rows, with room for the "…" when some are left out.
  /// Measured, since three short tram numbers fit in a row but only two of "301".
  int _fitting(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    double measure(String text, TextStyle? style) {
      final p = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = p.width;
      p.dispose();
      return width;
    }

    // Counts a border for every badge: at worst one line fewer is shown.
    final widths = [
      for (final l in lines.take(_rows * 4)) math.max(32.0, measure(l.line, LineBadge.textStyle(compact: true)) + 16),
    ];
    final more = measure('…', Theme.of(context).textTheme.labelLarge) + 8;
    bool fits(Iterable<double> items) {
      var row = 1;
      var x = 0.0;
      for (final w in items) {
        if (x > 0 && x + _gap + w > _width) {
          row++;
          x = 0;
        }
        x += (x > 0 ? _gap : 0) + w;
      }
      return row <= _rows;
    }

    for (var n = widths.length; n > 1; n--) {
      if (fits([...widths.take(n), if (n < lines.length) more])) return n;
    }
    return math.min(1, lines.length);
  }

  @override
  Widget build(BuildContext context) {
    final shown = lines.take(_fitting(context)).toList();
    // A fixed width, not a maximum: rows size themselves from intrinsic heights, and the stop name
    // must be measured at the width it is laid out at, or a wrapped name overflows.
    return SizedBox(
      width: _width,
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center, // bus badges carry a border and are taller
        spacing: _gap,
        runSpacing: _gap,
        children: [
          // LineBadge centres its text and so takes all the width it is offered: size it to its content.
          for (final l in shown)
            IntrinsicWidth(
              child: LineBadge(line: l.line, mode: l.mode, operator: l.operator, at: at, compact: true),
            ),
          if (lines.length > shown.length)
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

class StopTile extends StatelessWidget {
  const StopTile({super.key, required this.stop, this.onTap, this.trailing, this.leading, this.lines = const []});

  final Stop stop;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;

  /// Lines departing from the stop, shown beside its name.
  final List<StopLine> lines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distance = stop.distance == null ? null : formatDistance(stop.distance!);
    final end = trailing ?? (onTap != null ? chevron(context) : null);
    return ListTile(
      leading: leading ?? Icon(pickIcon(context, Icons.place_outlined, CupertinoIcons.placemark)),
      minVerticalPadding: lines.isEmpty ? null : 6,
      // The badges belong to the title: a tile grows with its title, but not with what trails it,
      // and there large text ran into the next stop.
      title: lines.isEmpty
          ? Text(stop.name)
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(stop.name),
                      if (distance != null)
                        Text(
                          distance,
                          style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                LineBadges(lines: lines, at: stop),
              ],
            ),
      subtitle: lines.isEmpty && distance != null ? Text(distance) : null,
      trailing: end,
      onTap: onTap,
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: cs.outline),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

/// The time column of a departure: its own tap target (minutes / clock times),
/// a bit larger than the text so it is easy to hit.
class _TimeTapTarget extends StatelessWidget {
  const _TimeTapTarget({required this.onTap, required this.hint, required this.child});

  final VoidCallback? onTap;
  final String hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return Semantics(
      button: true,
      onTapHint: hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.only(left: 12), child: child),
      ),
    );
  }
}
