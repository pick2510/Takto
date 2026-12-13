import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';

// ---------------------------------------------------------------- line badge

/// Distinct colours for tram and bus lines, so lines are easy to tell apart
/// (the original app coloured line numbers too). Chosen by a stable hash.
const _linePalette = [
  Color(0xFFD32F2F),
  Color(0xFF388E3C),
  Color(0xFF1565C0),
  Color(0xFF6D4C41),
  Color(0xFFEF6C00),
  Color(0xFF8E24AA),
  Color(0xFF00838F),
  Color(0xFFC2185B),
  Color(0xFF37474F),
  Color(0xFF283593),
  Color(0xFF9E9D24),
  Color(0xFF9A7B00),
  Color(0xFF00695C),
  Color(0xFF5E35B1),
  Color(0xFFBF360C),
  Color(0xFF33691E),
];

/// Numbered lines get consecutive palette colours, so neighbouring line
/// numbers never share one; other names use a stable hash.
Color _lineColor(String line) {
  final n = int.tryParse(line);
  if (n != null) return _linePalette[n % _linePalette.length];
  var h = 0;
  for (final c in line.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _linePalette[h % _linePalette.length];
}

class LineBadge extends StatelessWidget {
  const LineBadge({super.key, required this.line, required this.mode, this.compact = false});

  final String line;
  final TransportMode mode;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = switch (mode) {
      TransportMode.train => (const Color(0xFFEB0000), Colors.white, null),
      TransportMode.suburban => (Colors.white, Colors.black, Colors.black),
      TransportMode.tram => (_lineColor(line), Colors.white, null),
      TransportMode.bus => (Colors.white, _lineColor(line), _lineColor(line)),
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
        style: TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: compact ? 12 : 15, height: 1.1),
      ),
    );
  }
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

String formatClock(DateTime t) => _hm.format(t);

/// "now", "3'", "58'", then the clock time beyond an hour.
String formatRelative(DateTime t, DateTime now) {
  final m = t.difference(now).inSeconds / 60;
  if (m < 0.5) return 'now';
  if (m < 60) return "${m.round()}'";
  return _hm.format(t);
}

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
  });

  final Departure d;
  final bool relative;
  final DateTime now;
  final VoidCallback? onTap;
  final VoidCallback? onLineTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final delay = d.delayMinutes;
    final late = delay >= 3;
    final strike = d.cancelled ? TextDecoration.lineThrough : null;
    final timeText = relative ? formatRelative(d.effective, now) : formatClock(d.planned);

    final sub = <InlineSpan>[];
    if (d.quay != null) {
      sub.add(
        TextSpan(
          text: 'Pl. ${d.quay}',
          style: d.quayChanged
              ? TextStyle(color: cs.onErrorContainer, backgroundColor: cs.errorContainer, fontWeight: FontWeight.w700)
              : null,
        ),
      );
    }
    if (d.cancelled) {
      if (sub.isNotEmpty) sub.add(const TextSpan(text: '  ·  '));
      sub.add(
        TextSpan(
          text: 'Cancelled',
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
              child: LineBadge(line: d.line, mode: d.mode),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    d.destination,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(decoration: strike),
                  ),
                  if (sub.isNotEmpty)
                    Text.rich(
                      TextSpan(children: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timeText,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    decoration: strike,
                    color: late ? cs.error : null,
                  ),
                ),
                if (!relative && delay > 0)
                  Text('+$delay', style: theme.textTheme.labelMedium?.copyWith(color: late ? cs.error : cs.primary))
                else if (relative && delay > 0)
                  Text(
                    '${formatClock(d.planned)} +$delay',
                    style: theme.textTheme.labelSmall?.copyWith(color: late ? cs.error : cs.primary),
                  )
                else if (d.realtime && d.estimated != null)
                  Icon(Icons.sensors, size: 14, color: cs.primary),
              ],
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
            Text('Live', style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
      );
    }
    final text = source == DataSource.offline
        ? 'Offline timetable, no real-time data${reason == null ? '' : '\n$reason'}'
        : 'No data. ${reason ?? ''}\nDownload the offline timetable in Settings.';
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

class StopTile extends StatelessWidget {
  const StopTile({super.key, required this.stop, this.onTap, this.trailing, this.leading});

  final Stop stop;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading ?? const Icon(Icons.place_outlined),
      title: Text(stop.name),
      subtitle: stop.distance == null ? null : Text(formatDistance(stop.distance!)),
      trailing: trailing,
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
