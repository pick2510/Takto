import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:takto/data/stop_timetable.dart';
import 'package:takto/data/timetable_db.dart';
import 'package:takto/models.dart';
import 'package:takto/ui/timetable_pdf.dart';

const here = Stop(ref: 'here', name: 'Here');
Stop at(String n) => Stop(ref: n, name: n);

// Monday 4 January 2027, 26 weeks.
final start = DateTime(2027, 1, 4);
const days = 26 * 7;

Uint8List on(bool Function(DateTime) runs) {
  final bits = Uint8List((days + 7) ~/ 8);
  for (var i = 0; i < days; i++) {
    if (runs(DateTime(2027, 1, 4 + i))) bits[i >> 3] |= 1 << (i & 7);
  }
  return bits;
}

int hm(int h, int m) => (h * 60 + m) * 60;

LinePattern pattern(int id, String to, List<(int, Uint8List)> trips, {String next = 'next', String? last}) =>
    LinePattern(
      id: id,
      headsign: to,
      operator: 'op',
      mode: TransportMode.bus,
      stops: [(here, 60), (at(next), 180), (at(last ?? to), 600)],
      trips: trips,
    );

List<LineDirection> directions(List<LinePattern> p) =>
    directionsOf(here, '7', p, feedStart: start, feedEnd: DateTime(2027, 1, 4 + days - 1));

String show(StopTimetable t, int column, int hour) => [
  for (final e in t.columns[column][hour] ?? const <TimetableEntry>[])
    '${e.minute}${e.note ?? ''}'.replaceAll('null', ''),
].join(' ');

bool weekday(DateTime d) => d.weekday < 6;

void main() {
  final easter = DateTime(2027, 3, 29); // Easter Monday
  final work = on((d) => weekday(d) && d != easter);
  final saturday = on((d) => d.weekday == 6);
  final sunday = on((d) => d.weekday == 7 || d == easter);

  test('columns by day type, public holidays like Sundays, midnight belongs to the evening before', () {
    final t = StopTimetable.of(
      directions([
        pattern(1, 'End', [
          (hm(8, 5), work),
          (hm(8, 35), work),
          (hm(9, 0), saturday),
          (hm(10, 0), sunday),
          (hm(24, 10), sunday),
        ]),
      ]).single,
      DateTime(2027, 1, 13),
    )!;
    expect((show(t, 0, 8), show(t, 1, 9), show(t, 2, 10), show(t, 2, 24)), ('5 35', '0', '0', '10'));
    expect(t.hours.first, 8);
    expect(t.hours.last, 24);
    expect(t.likeSunday, [easter]);
    expect([...t.likeSaturday, ...t.special, ...t.notes], isEmpty);
    expect((t.from, t.to), (DateTime(2027, 1, 13), DateTime(2027, 7, 4)));
    expect(t.route.map((r) => r.$2), [0, 2, 9]);
  });

  test('after midnight on the new day: below 23, in the column of the evening before', () {
    final all = on((_) => true);
    final t = StopTimetable.of(
      directions([
        pattern(1, 'End', [
          for (var h = 5; h < 24; h++) (hm(h, 21), all),
          (hm(0, 21), all),
          // Nights to Saturday and Sunday, as the feed has them: on Saturday and Sunday at 00:54.
          (hm(0, 54), on((d) => d.weekday > 5)),
        ]),
      ]).single,
      start,
    )!;
    expect((t.hours.first, t.hours.last), (5, 24));
    expect([for (var c = 0; c < 3; c++) show(t, c, 24)], ['21 540', '21 54', '21']);
    expect(t.notes, const [
      TimetableNote(weekdays: [5]),
    ]);
    expect(t.special, isEmpty); // not even the feed's last day, whose night is not in it
  });

  test('a line through the night starts at four', () {
    final all = on((_) => true);
    final t = StopTimetable.of(
      directions([
        pattern(1, 'End', [for (var h = 0; h < 24; h++) (hm(h, 30), all)]),
      ]).single,
      start,
    )!;
    expect((t.hours.first, t.hours.last), (4, 27));
  });

  test('notes: only some weekdays, another destination', () {
    final t = StopTimetable.of(
      directions([
        pattern(1, 'End', [
          for (var h = 10; h < 18; h++) (hm(h, 0), work),
          (hm(8, 5), work),
          (hm(23, 50), on((d) => d.weekday == 5 && d != easter)),
        ]),
        pattern(2, 'Depot', [(hm(23, 55), work)]),
      ]).single,
      start,
    )!;
    expect((show(t, 0, 8), show(t, 0, 23)), ('5', '500 551'));
    expect(t.notes, const [
      TimetableNote(weekdays: [5]),
      TimetableNote(destination: 'Depot'),
    ]);
  });

  test('another way there: the stops it adds and leaves out, and days without a stop are special', () {
    final fair = DateTime(2027, 2, 3);
    LinePattern way(int id, List<String> stops, List<(int, Uint8List)> trips) => LinePattern(
      id: id,
      headsign: 'End',
      operator: 'op',
      mode: TransportMode.bus,
      stops: [(here, 0), for (final (i, s) in stops.indexed) (at(s), 120 * (i + 1))],
      trips: trips,
    );
    final normal = on((d) => weekday(d) && d != easter && d != fair);
    final t = StopTimetable.of(
      directions([
        way(1, ['A', 'B', 'C', 'End'], [(hm(8, 5), normal), (hm(8, 15), work), (hm(8, 45), work)]),
        way(2, ['X', 'C', 'End'], [(hm(8, 25), work)]),
        way(3, ['A', 'B', 'End'], [(hm(8, 5), on((d) => d == fair))]), // C is closed that day
      ]).single,
      start,
    )!;
    expect(show(t, 0, 8), '5 15 250 45');
    expect(t.notes, const [
      TimetableNote(via: ['X'], skips: ['A', 'B']),
    ]);
    expect(t.route.map((r) => r.$1.name), ['Here', 'A', 'B', 'C', 'End']);
    // Drawn below the route: off it after the first stop, back at C.
    expect(t.other!.$1, 0);
    final (from, to, own) = detourParts(t.route, t.other!.$2).single;
    expect((from, to, own.single.$1.name), (0, 3, 'X'));
    expect(detourParts(t.route, [t.route[0], t.route[3], t.route[1]]), isEmpty); // another order
    expect(t.special, [fair]);
  });

  test('the period ends where the timetable changes for good; a different week is listed', () {
    final change = DateTime(2027, 5, 3);
    bool holidays(DateTime d) => !d.isBefore(DateTime(2027, 2, 8)) && d.isBefore(DateTime(2027, 2, 20));
    final d = directions([
      pattern(1, 'End', [
        (hm(8, 5), on((d) => weekday(d) && d.isBefore(change) && !holidays(d))),
        (hm(8, 20), on((d) => weekday(d) && holidays(d))),
        (hm(8, 10), on((d) => weekday(d) && !d.isBefore(change))),
      ]),
    ]).single;
    final before = StopTimetable.of(d, start)!;
    expect((show(before, 0, 8), before.to), ('5', DateTime(2027, 5, 2)));
    expect(dateList(before.special), '08.02.–19.02.');
    // Two weeks before the change, today's timetable still counts, not the longer one after it.
    final late = StopTimetable.of(d, DateTime(2027, 4, 19))!;
    expect((show(late, 0, 8), late.to), ('5', DateTime(2027, 5, 2)));
    expect(show(StopTimetable.of(d, change)!, 0, 8), '10');
    expect(StopTimetable.of(d, DateTime(2028)), isNull);
  });

  test('exported in the holidays: the usual timetable, with the holidays listed', () {
    bool holidays(DateTime d) => !d.isBefore(DateTime(2027, 2, 8)) && d.isBefore(DateTime(2027, 2, 20));
    final d = directions([
      pattern(1, 'End', [
        (hm(8, 5), on((d) => weekday(d) && !holidays(d))),
        (hm(8, 20), on((d) => weekday(d) && holidays(d))),
      ]),
    ]).single;
    final t = StopTimetable.of(d, DateTime(2027, 2, 8))!;
    expect((show(t, 0, 8), dateList(t.special)), ('5', '08.02.–19.02.'));
  });

  test('minutes along the route are those of most trips, not of a quicker late one', () {
    LinePattern timed(int id, int end, List<(int, Uint8List)> trips) => LinePattern(
      id: id,
      headsign: 'End',
      operator: 'op',
      mode: TransportMode.bus,
      stops: [(here, 0), (at('A'), 120), (at('End'), end)],
      trips: trips,
    );
    final t = StopTimetable.of(
      directions([
        timed(1, 1200, [(hm(23, 0), work)]),
        timed(2, 1800, [(hm(8, 0), work), (hm(9, 0), work)]),
      ]).single,
      start,
    )!;
    expect(t.route.last.$2, 30);
  });

  LinePattern through(int id, String to, List<(String, int)> stops, List<(int, Uint8List)> trips) => LinePattern(
    id: id,
    headsign: to,
    operator: 'op',
    mode: TransportMode.train,
    stops: [(here, 0), for (final (s, m) in stops) (at(s), m * 60)],
    trips: trips,
  );

  test('two branches: both in the title, a letter for each, the second drawn from the fork', () {
    final all = on((_) => true);
    final t = StopTimetable.of(
      directions([
        through(1, 'North', [('Fork', 8), ('N', 20), ('North', 30)], [for (var h = 6; h < 22; h++) (hm(h, 8), all)]),
        through(2, 'East', [('Fork', 8), ('East', 40)], [for (var h = 6; h < 21; h++) (hm(h, 38), all)]),
        through(3, 'Fork', [('Fork', 8)], [(hm(23, 0), all)]),
      ]).single,
      start,
    )!;
    expect(t.destination, 'North / East');
    expect(show(t, 0, 8), '80 381');
    expect(t.notes.map((n) => n.destination), ['North', 'East', 'Fork']);
    final (from, to, own) = detourParts(t.route, t.other!.$2).single;
    expect((t.other!.$1, from, to, own.single.$1.name), (1, 1, null, 'East'));
  });

  test('where a good part goes further, that is the destination', () {
    final all = on((_) => true);
    final t = StopTimetable.of(
      directions([
        through(1, 'Town', [('Town', 30)], [for (var h = 6; h < 20; h++) (hm(h, 0), all)]),
        through(2, 'City', [('Town', 30), ('City', 50)], [for (var h = 6; h < 14; h++) (hm(h, 30), all)]),
      ]).single,
      start,
    )!;
    expect(t.destination, 'City');
    expect(show(t, 0, 8), '00 30');
    expect((t.notes.single.destination, t.other), ('Town', null));
  });

  test('a train the feed cuts in two runs through to its destination', () async {
    sqfliteFfiInit();
    final raw = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    for (final sql in [
      'CREATE TABLE meta(key TEXT, value TEXT)',
      'CREATE TABLE stops(id INTEGER PRIMARY KEY, ref TEXT, name TEXT, norm TEXT, lat REAL, lon REAL)',
      'CREATE TABLE routes(id INTEGER PRIMARY KEY, short_name TEXT, category TEXT, type INTEGER, agency TEXT)',
      'CREATE TABLE patterns(id INTEGER PRIMARY KEY, route_id INTEGER, headsign TEXT)',
      'CREATE TABLE pattern_stops(pattern_id INTEGER, seq INTEGER, stop_id INTEGER, arr INTEGER, dep INTEGER, board INTEGER)',
      'CREATE TABLE trips(pattern_id INTEGER, service_id INTEGER, start INTEGER)',
      'CREATE TABLE services(id INTEGER PRIMARY KEY, bits BLOB)',
      "INSERT INTO meta VALUES('schema','2'),('feed_start','20270104'),('feed_end','20270704')",
      "INSERT INTO stops VALUES(1,'w','Winterthur','',0,0),(2,'s','Schaffhausen','',0,0),(3,'h','Herblingen','',0,0),(4,'t','Thayngen','',0,0)",
      "INSERT INTO routes VALUES(1,'S24','S',109,'SBB')",
      "INSERT INTO patterns VALUES(1,1,'Thayngen'),(2,1,'Thayngen'),(3,1,'Winterthur')",
      'INSERT INTO pattern_stops VALUES(1,0,1,0,0,1),(1,1,2,1620,1620,1),(2,0,2,0,0,1),(2,1,3,300,300,1),(2,2,4,600,600,1),(3,0,2,0,0,1),(3,1,1,1620,1620,1)',
      // 08:19 to 08:46, on at 08:48; the one an hour later is another train.
      'INSERT INTO trips VALUES(1,1,29940),(2,1,31680),(2,1,35280),(3,1,31800)',
    ]) {
      await raw.execute(sql);
    }
    await raw.insert('services', {'id': 1, 'bits': on((_) => true)});
    final db = await TimetableDb.fromSource(SqfliteSource(raw));
    final d = (await db.lineDirections(const Stop(ref: 'w', name: 'Winterthur'), 'S24')).single;
    expect(
      [for (final (s, m) in StopTimetable.of(d, start)!.route) '${s.name} $m'],
      ['Winterthur 0', 'Schaffhausen 27', 'Herblingen 34', 'Thayngen 39'],
    );
    await db.close();
  });

  test('directions: short workings and branches join, the way back does not', () {
    final all = on((_) => true);
    final d = directions([
      pattern(1, 'East', [(hm(8, 0), all), (hm(9, 0), all)]),
      pattern(2, 'Halfway', [(hm(8, 30), all)]),
      pattern(3, 'East', [(hm(8, 45), all)], next: 'express'),
      pattern(4, 'West', [(hm(8, 15), all)], next: 'back'),
    ]);
    expect(d.map((d) => (d.destination, d.patterns.length)), [('East', 3), ('West', 1)]);
  });

  test('a long line: the ends, short workings and the stops with most lines, spread out', () {
    final route = [for (var i = 0; i < 40; i++) (at('s$i'), i)];
    final got = selectStops(route, max: 12, lines: {'s20': 9, 's21': 3, 's33': 6}, ends: {'s27'});
    expect(got, hasLength(12));
    expect(got, containsAllInOrder([0, 1, 20, 27, 33, 39]));
    final gaps = [for (var i = 1; i < got.length; i++) got[i] - got[i - 1]];
    expect(gaps.reduce((a, b) => a > b ? a : b), lessThan(9));
    expect(selectStops(route.take(12).toList(), max: 12), hasLength(12));
  });

  test('dates in a row become a range', () {
    expect(dateList([DateTime(2027, 1, 1), DateTime(2027, 1, 2), DateTime(2027, 5, 1)]), '01.01., 02.01., 01.05.');
  });

  test('phone pack and web copy give the same directions', () async {
    sqfliteFfiInit();
    const hb = Stop(ref: 'ch:1:sloid:91000', name: 'Zürich, Bahnhofplatz/HB');
    final got = <String>[];
    for (final f in ['mini.sqlite', 'mini_web.sqlite']) {
      final db = await TimetableDb.open(File('test/fixtures/$f').absolute.path, factory: databaseFactoryFfi);
      final d = await db.lineDirections(hb, '4');
      expect(d, isNotEmpty);
      expect(await db.lineDirections(hb, 'no such line'), isEmpty);
      final t = StopTimetable.of(d.first, DateTime(2026, 12, 7))!;
      got.add(
        '${d.first.destination} ${t.route.map((r) => '${r.$1.name} ${r.$2}')} '
        '${[for (var c = 0; c < 3; c++)
          for (final h in t.hours) '$c/$h: ${show(t, c, h)}']} ${t.special}',
      );
      await db.close();
    }
    expect(got[0], got[1]);
    expect(got[0], contains('0/8: 0'));
  });
}
