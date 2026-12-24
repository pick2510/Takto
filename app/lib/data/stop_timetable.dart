import 'dart:math' as math;
import 'dart:typed_data';

import '../models.dart';

/// All trips of one stop sequence that leave a stop as one line.
class LinePattern {
  const LinePattern({
    required this.id,
    required this.headsign,
    required this.operator,
    required this.mode,
    required this.stops,
    required this.trips,
    this.second,
  });

  final int id;
  final String headsign;
  final String? operator;
  final TransportMode mode;

  /// From the stop on: each stop with the seconds from the trip's start to the arrival (at the stop
  /// itself, the departure).
  final List<(Stop, int)> stops;

  /// The same for the other half of a train that is divided on the way ("Neuchâtel | Avenches").
  final List<(Stop, int)>? second;

  /// Tells apart what serves other stops.
  String get way =>
      [for (final (s, _) in stops) s.ref, for (final (s, _) in second ?? const <(Stop, int)>[]) s.ref].join('>');

  /// Departure at the stop in seconds of the service day, and the calendar (bit i: feed start + i days).
  final List<(int, Uint8List)> trips;
}

/// One way a line leaves a stop: what a timetable at the stop shows on one sheet.
class LineDirection {
  LineDirection({
    required this.stop,
    required this.line,
    required this.patterns,
    required this.feedStart,
    required this.feedEnd,
  });

  final Stop stop;
  final String line;
  final List<LinePattern> patterns;
  final DateTime feedStart;
  final DateTime feedEnd;

  String? get operator => patterns.first.operator;
  TransportMode get mode => patterns.first.mode;

  /// The pattern with the most trips to the usual destination.
  late final LinePattern main = () {
    final byHeadsign = <String, int>{};
    for (final p in patterns) {
      byHeadsign[p.headsign] = (byHeadsign[p.headsign] ?? 0) + _tripDays(p);
    }
    final top = byHeadsign.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    return patterns.where((p) => p.headsign == top).reduce((a, b) => _tripDays(b) > _tripDays(a) ? b : a);
  }();

  String get destination => main.headsign;

  /// How much runs this way over the year, to list the main directions first.
  late final int tripDays = patterns.fold(0, (n, p) => n + _tripDays(p));

  /// The stop after this one on the usual way.
  Stop get next => main.stops[1].$1;
}

int _tripDays(LinePattern p) => p.trips.fold(0, (n, t) => n + t.$2.fold(0, (m, b) => m + _bits[b]));
final _bits = [for (var i = 0; i < 256; i++) i.toRadixString(2).replaceAll('0', '').length];

/// Splits a line's patterns into directions: two go the same way when they have the next stop or the
/// last one in common (short workings, expresses, branches).
List<LineDirection> directionsOf(
  Stop stop,
  String line,
  List<LinePattern> patterns, {
  required DateTime feedStart,
  required DateTime feedEnd,
}) {
  final groups = <(Set<String>, List<LinePattern>)>[];
  for (final p in patterns) {
    if (p.stops.length < 2 || p.trips.isEmpty) continue;
    final keys = {'${p.operator}>${p.stops[1].$1.ref}', '${p.operator}|${p.stops.last.$1.ref}'};
    final same = groups.where((g) => g.$1.any(keys.contains)).toList();
    final joined = ({...keys, for (final g in same) ...g.$1}, [for (final g in same) ...g.$2, p]);
    groups
      ..removeWhere(same.contains)
      ..add(joined);
  }
  return [
    for (final (_, ps) in groups)
      LineDirection(stop: stop, line: line, patterns: ps, feedStart: feedStart, feedEnd: feedEnd),
  ]..sort((a, b) => b.tripDays.compareTo(a.tripDays));
}

/// A departure in the table: the minute, and what sets it apart from the rest of its column.
class TimetableEntry {
  const TimetableEntry(this.minute, {this.note});
  final int minute;

  /// Index into [StopTimetable.notes]; null for a departure on all the column's days to the usual destination.
  final int? note;
}

/// A footnote: the weekdays (1 = Monday) a departure is limited to, another destination, or another way
/// there: the names of the stops it serves in addition ([via]) and of those it leaves out ([skips]).
class TimetableNote {
  const TimetableNote({this.weekdays = const [], this.destination, this.via = const [], this.skips = const []});
  final List<int> weekdays;
  final String? destination;
  final List<String> via, skips;

  String get _key => [weekdays.join(','), destination ?? '', via.join('|'), skips.join('|')].join('#');

  @override
  bool operator ==(Object other) => other is TimetableNote && other._key == _key;
  @override
  int get hashCode => _key.hashCode;
}

/// The timetable of one [LineDirection] as it hangs at the stop: hour by hour for Monday to Friday,
/// Saturday, and Sunday with the public holidays.
class StopTimetable {
  const StopTimetable({
    required this.direction,
    required this.destinations,
    required this.route,
    this.other,
    required this.from,
    required this.to,
    required this.columns,
    required this.notes,
    required this.likeSaturday,
    required this.likeSunday,
    required this.special,
  });

  final LineDirection direction;

  /// Where these departures go: the usual destination, then those of other branches with a good share.
  final List<String> destinations;

  /// All of them, as on the front of the vehicle: "Thayngen / Weinfelden".
  String get destination => destinations.join(' / ');

  /// The stops ahead on the way most of these departures take, with the minutes to them.
  final List<(Stop, int)> route;

  /// The most common other way, to the same place or on another branch: its footnote and its stops. No
  /// footnote for the other half of a train that is divided: every departure goes both ways.
  final (int?, List<(Stop, int)>)? other;

  /// The days the table holds for.
  final DateTime from, to;

  /// Monday-Friday, Saturday, Sunday: hour of the service day (24 = midnight) to its departures.
  final List<Map<int, List<TimetableEntry>>> columns;
  final List<TimetableNote> notes;

  /// Days in the period that run as on a Saturday or Sunday (public holidays), and those that run
  /// like none of the columns.
  final List<DateTime> likeSaturday, likeSunday, special;

  /// First to last hour with a departure in any column.
  List<int> get hours {
    final all = {for (final c in columns) ...c.keys}.toList()..sort();
    return all.isEmpty ? const [] : [for (var h = all.first; h <= all.last; h++) h];
  }

  /// The feed knows no day types, only the days each trip runs. The usual Monday, Tuesday... is what
  /// most of them look like in the weeks from [today] on; the period ends where that stops being so.
  static StopTimetable? of(LineDirection d, DateTime today) {
    DateTime day(int i) => DateTime(d.feedStart.year, d.feedStart.month, d.feedStart.day + i);
    int index(DateTime t) => DateTime.utc(
      t.year,
      t.month,
      t.day,
    ).difference(DateTime.utc(d.feedStart.year, d.feedStart.month, d.feedStart.day)).inDays;

    final first = index(today) < 0 ? 0 : index(today);
    final count = index(d.feedEnd) + 1;
    if (first >= count) return null;

    // What leaves on each day: (minute, destination, stops served), copies of a trip once.
    final ids = <(int, String, String), int>{};
    final ways = <String, LinePattern>{}; // stops served -> the pattern most trips run as
    // The first departure of the morning: what leaves earlier belongs to the night before.
    final morning = _morning([
      for (final p in d.patterns)
        for (final (dep, _) in p.trips) dep,
    ]);
    final runs = <(int, Uint8List)>[
      for (final p in d.patterns)
        for (final (dep, days) in p.trips)
          if (dep < morning)
            (ids.putIfAbsent((dep ~/ 60 + 24 * 60, p.headsign, p.way), () => ids.length), _dayBefore(days, count))
          else
            (ids.putIfAbsent((dep ~/ 60, p.headsign, p.way), () => ids.length), days),
    ];
    // The most common trip first: its times are shown on the route, not those of a quick late one.
    for (final p in [...d.patterns]..sort((a, b) => _tripDays(b).compareTo(_tripDays(a)))) {
      ways.putIfAbsent(p.way, () => p);
    }
    final entries = ids.keys.toList();
    final onDay = <Set<int>>[
      for (var i = 0; i < count; i++)
        {
          for (final (id, days) in runs)
            if (i >> 3 < days.length && days[i >> 3] & (1 << (i & 7)) != 0) id,
        },
    ];
    final signature = [for (final s in onDay) (s.toList()..sort()).join(',')];

    /// The most common day of each weekday (0 = Monday) in [from, to); on a tie the one with more trips.
    List<int?> typical(int from, int to) {
      final out = List<int?>.filled(7, null);
      for (var w = 0; w < 7; w++) {
        final seen = <String, (int, int)>{}; // signature -> (days, one of them)
        for (var i = from; i < to; i++) {
          if (day(i).weekday - 1 != w) continue;
          final (n, at) = seen[signature[i]] ?? (0, i);
          seen[signature[i]] = (n + 1, at);
        }
        if (seen.isEmpty) continue;
        out[w] = seen.values
            .reduce((a, b) => b.$1 > a.$1 || (b.$1 == a.$1 && onDay[b.$2].length > onDay[a.$2].length) ? b : a)
            .$2;
      }
      return out;
    }

    bool fits(int i, List<int?> usualDays) {
      final own = usualDays[day(i).weekday - 1], sunday = usualDays[6];
      return own != null && signature[i] == signature[own] || sunday != null && signature[i] == signature[sunday];
    }

    /// The first day of three weeks in a row, from [from] on, in which most days are not as usual.
    int changeAfter(int from, List<int?> usualDays) {
      for (var i = from; i < count; i++) {
        if (fits(i, usualDays)) continue;
        final to = i + 21 < count ? i + 21 : count;
        final fit = [
          for (var k = i; k < to; k++)
            if (fits(k, usualDays)) k,
        ].length;
        if (to - i >= 7 && fit * 2 < to - i) return i;
      }
      return count;
    }

    var end = first + 70 < count ? first + 70 : count;
    var usualDays = typical(first, end);
    // A new timetable that starts within these weeks can be the most common one, but today's is what
    // counts: so when the usual days begin only later and never came before today. (Holidays with
    // fewer trips differ too, but the usual days were there before them.)
    bool usualRun(int i) => onDay[i].isNotEmpty && signature[i] == signature[usualDays[day(i).weekday - 1] ?? i];
    final soon = [
      for (var i = first; i < end && i < first + 14; i++)
        if (onDay[i].isNotEmpty) fits(i, usualDays),
    ];
    if (soon.where((f) => !f).length * 2 > soon.length) {
      final before = [for (var i = first - 28 < 0 ? 0 : first - 28; i < first; i++) i].any(usualRun);
      final begins = [for (var i = first; i < end; i++) i].where(usualRun).firstOrNull;
      if (!before && begins != null && begins > first) {
        end = begins;
        usualDays = typical(first, end);
      }
    }
    var change = changeAfter(first, usualDays);
    if (change <= first) change = end;

    // How many departures of a usual week take each way.
    final taken = <(String, String), int>{};
    for (final u in usualDays.nonNulls) {
      for (final id in onDay[u]) {
        final (_, headsign, way) = entries[id];
        taken[(headsign, way)] = (taken[(headsign, way)] ?? 0) + 1;
      }
    }
    if (taken.isEmpty) {
      return StopTimetable(
        direction: d,
        destinations: [d.destination],
        route: _minutes(d.main),
        from: day(first),
        to: day(change - 1),
        columns: const [{}, {}, {}],
        notes: const [],
        likeSaturday: const [],
        likeSunday: const [],
        special: const [],
      );
    }
    final all = taken.values.reduce((a, b) => a + b);
    final byHeadsign = <String, int>{};
    for (final MapEntry(key: (headsign, _), value: n) in taken.entries) {
      byHeadsign[headsign] = (byHeadsign[headsign] ?? 0) + n;
    }
    LinePattern wayTo(String headsign) =>
        ways[taken.entries.where((e) => e.key.$1 == headsign).reduce((a, b) => b.value > a.value ? b : a).key.$2]!;
    bool passes(LinePattern p, LinePattern end) => p.stops.any((s) => s.$1.ref == end.stops.last.$1.ref);

    // The usual destination, or where a good part of its trips goes on to.
    final common = byHeadsign.keys.where((h) => byHeadsign[h]! * 5 >= all).toList()
      ..sort((a, b) => byHeadsign[b]!.compareTo(byHeadsign[a]!));
    var usual = byHeadsign.entries.reduce((a, b) => b.value > a.value ? b : a).key;
    for (final h in common) {
      final further = wayTo(h);
      if (h != usual && passes(further, wayTo(usual)) && !passes(wayTo(usual), further)) usual = h;
    }
    final main = wayTo(usual);
    final destinations = [
      usual,
      for (final h in common)
        if (h != usual && !passes(main, wayTo(h)) && !passes(wayTo(h), main)) h,
    ];

    final notes = <TimetableNote>[];
    int? noteOf(TimetableNote n) {
      if (n == const TimetableNote()) return null;
      final i = notes.indexOf(n);
      if (i >= 0) return i;
      notes.add(n);
      return notes.length - 1;
    }

    Map<int, List<TimetableEntry>> column(List<int> weekdays) {
      final on = <int, List<int>>{};
      for (final w in weekdays) {
        for (final id in usualDays[w] == null ? const <int>{} : onDay[usualDays[w]!]) {
          (on[id] ??= []).add(w + 1);
        }
      }
      final out = <int, List<TimetableEntry>>{};
      final sorted = on.keys.toList()
        ..sort((a, b) => entries[a].$1 != entries[b].$1 ? entries[a].$1 - entries[b].$1 : a - b);
      for (final id in sorted) {
        final (minute, headsign, way) = entries[id];
        final (via, skips) = _detour(main, ways[way]!);
        (out[minute ~/ 60] ??= []).add(
          TimetableEntry(
            minute % 60,
            note: noteOf(
              TimetableNote(
                weekdays: on[id]!.length == weekdays.length ? const [] : on[id]!,
                // With several in the title, each departure says which it is.
                destination: headsign == usual && destinations.length == 1 ? null : headsign,
                via: via,
                skips: skips,
              ),
            ),
          ),
        );
      }
      return out;
    }

    final columns = [
      column([0, 1, 2, 3, 4]),
      column([5]),
      column([6]),
    ];
    // The most common other way that is not just shorter.
    (int?, List<(Stop, int)>)? other = main.second == null ? null : (null, _since(main.second!));
    final rest = taken.entries.where((e) => !identical(ways[e.key.$2], main)).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    for (final MapEntry(key: (headsign, way), value: _) in rest) {
      if (other != null) break;
      final p = ways[way]!;
      final (via, skips) = _detour(main, p);
      final branch = !passes(main, p);
      if (!branch && (headsign != usual || via.isEmpty && skips.isEmpty)) continue;
      final to = headsign == usual && destinations.length == 1 ? null : headsign;
      final note = notes.indexWhere(
        (n) => n.destination == to && n.via.join('|') == via.join('|') && n.skips.join('|') == skips.join('|'),
      );
      if (note < 0) continue;
      other = (note, _minutes(p));
      break;
    }
    final (likeSaturday, likeSunday, special) = (<DateTime>[], <DateTime>[], <DateTime>[]);
    for (var i = first; i < change; i++) {
      final w = day(i).weekday - 1;
      final own = usualDays[w];
      if (own != null && signature[i] == signature[own]) continue;
      bool as(int w) => usualDays[w] != null && signature[i] == signature[usualDays[w]!];
      (as(6)
              ? likeSunday
              : as(5)
              ? likeSaturday
              : special)
          .add(day(i));
    }
    return StopTimetable(
      direction: d,
      destinations: destinations,
      route: _minutes(main),
      other: other,
      from: day(first),
      to: day(change - 1),
      columns: columns,
      notes: notes,
      likeSaturday: likeSaturday,
      likeSunday: likeSunday,
      special: special,
    );
  }
}

/// When the day begins at a stop, in seconds: after the first pause of an hour and a half or more in the
/// small hours, at four where there is none. The feed has the train at 00:21 on some lines as 24:21 of the
/// evening before and on others (S26) as 00:21 of the new day; a timetable shows both below 23.
int _morning(List<int> departures) {
  final early = departures.where((d) => d < 6 * 3600).toSet().toList()..sort();
  if (early.isEmpty || early.first >= 4 * 3600) return 0;
  for (var i = 0; i < early.length; i++) {
    if (early[i] >= 4 * 3600) break;
    if (i + 1 == early.length || early[i + 1] - early[i] >= 90 * 60) return early[i] + 1;
  }
  return 4 * 3600;
}

/// [days] moved to the day before. The feed does not know the night after its last day ([count] days in
/// all): it is taken to be like that of the week before.
Uint8List _dayBefore(Uint8List days, int count) {
  bool on(int i) => i >= 0 && i >> 3 < days.length && days[i >> 3] & (1 << (i & 7)) != 0;
  final out = Uint8List((count + 7) >> 3);
  for (var i = 0; i < count; i++) {
    if (on(i + 1 < count ? i + 1 : i - 6)) out[i >> 3] |= 1 << (i & 7);
  }
  return out;
}

List<(Stop, int)> _minutes(LinePattern p) => _since(p.stops);

/// Minutes since the first stop.
List<(Stop, int)> _since(List<(Stop, int)> stops) => [for (final (s, t) in stops) (s, t ~/ 60 - stops.first.$2 ~/ 60)];

/// Where [detour] leaves [route] and joins it again, as indexes of [route], with its own stops between
/// them; null instead of the second index for a branch that does not come back. Empty when it does not
/// follow the route in order.
List<(int, int?, List<(Stop, int)>)> detourParts(List<(Stop, int)> route, List<(Stop, int)> detour) {
  final at = {for (final (i, (s, _)) in route.indexed) s.ref: i};
  final parts = <(int, int?, List<(Stop, int)>)>[];
  var last = 0;
  var own = <(Stop, int)>[];
  for (final stop in detour.skip(1)) {
    final i = at[stop.$1.ref];
    if (i == null) {
      own.add(stop);
      continue;
    }
    if (i <= last) return const [];
    if (own.isNotEmpty || i > last + 1) parts.add((last, i, own));
    (last, own) = (i, []);
  }
  if (own.isNotEmpty) parts.add((last, null, own));
  return parts;
}

/// The stops [p] serves off [main]'s way, and those of [main] it leaves out before its own last stop.
/// Nothing for a branch that ends elsewhere: its destination says enough.
(List<String>, List<String>) _detour(LinePattern main, LinePattern p) {
  final end = main.stops.lastIndexWhere((s) => s.$1.ref == p.stops.last.$1.ref);
  if (end < 0) return (const [], const []);
  final usual = {for (final (s, _) in main.stops.take(end + 1)) s.ref};
  final served = {for (final (s, _) in p.stops) s.ref};
  return (
    [
      for (final (s, _) in p.stops)
        if (!usual.contains(s.ref)) s.name,
    ],
    [
      for (final (s, _) in main.stops.take(end + 1))
        if (!served.contains(s.ref)) s.name,
    ],
  );
}

/// Which of [route]'s stops to show when only [max] fit, as indexes in order: the first, the next and
/// the last, those to [keep], where trips of [ends] stop short, then those with the most [lines] to change to, each
/// counting for more the longer the stretch without a stop shown around it.
List<int> selectStops(
  List<(Stop, int)> route, {
  required int max,
  Map<String, int> lines = const {},
  Set<String> ends = const {},
  Set<int> keep = const {},
}) {
  final n = route.length;
  if (n <= max) return [for (var i = 0; i < n; i++) i];
  final chosen = <int>{0, n - 1, 1, ...keep};
  // Asked for in the notes ("to Hauptbahnhof"), as far as they fit.
  for (var i = 0; i < n && chosen.length < max; i++) {
    if (ends.contains(route[i].$1.name)) chosen.add(i);
  }
  while (chosen.length < max) {
    var best = -1;
    var bestScore = -1.0;
    for (var i = 1; i < n - 1; i++) {
      if (chosen.contains(i)) continue;
      final before = chosen.where((c) => c < i).reduce(math.max), after = chosen.where((c) => c > i).reduce(math.min);
      final gap = math.min(i - before, after - i);
      final score = (1 + (lines[route[i].$1.ref] ?? 0)) * math.sqrt(gap);
      if (score > bestScore) (best, bestScore) = (i, score);
    }
    chosen.add(best);
  }
  return chosen.toList()..sort();
}
