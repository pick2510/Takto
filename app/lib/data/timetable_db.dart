/// Read-only access to the offline timetable pack built by `pipeline/build_packs.py`.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../models.dart';
import 'stop_timetable.dart';
import '../util/text.dart';

const supportedSchema = 2;

/// Read-only SQL against a timetable, wherever it is stored: a SQLite file on
/// phones, or a copy on the web server that the browser queries page by page.
abstract class SqlSource {
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]);
  Future<void> close();
}

class SqfliteSource implements SqlSource {
  SqfliteSource(this._db);
  final Database _db;

  @override
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]) => _db.rawQuery(sql, args);

  @override
  Future<void> close() => _db.close();
}

class TimetableDb {
  TimetableDb._(
    this._db,
    this.feedStart,
    this.feedEnd,
    this.created, {
    required this.webLayout,
    this.hasFeatures = false,
    this.hasOccupancy = false,
  });

  final SqlSource _db;
  final DateTime feedStart;
  final DateTime feedEnd;
  final String created;

  /// The copy the web version reads over HTTP (pipeline/make_web_db.py): data
  /// for one screen sits together in compressed blocks, to keep requests few.
  final bool webLayout;

  /// Whether trips carry on-board features and the occupancy forecast (meta "extras"); older
  /// packs have neither.
  final bool hasFeatures;
  final bool hasOccupancy;

  /// Feature sets by id, as HRDF attribute codes ("WR", "VR"...), loaded as departures need them.
  final Map<int, List<String>> _featureSets = {};

  /// Service calendars, loaded as departures need them.
  final Map<int, Uint8List> _services = {};
  bool _allServicesLoaded = false;

  /// Recently opened departure blocks (web layout), so refreshing a board
  /// does not fetch it again.
  final Map<String, List<Object?>> _blocks = {};

  static Future<TimetableDb> open(String path, {required DatabaseFactory factory}) async {
    final db = await factory.openDatabase(path, options: OpenDatabaseOptions(readOnly: true, singleInstance: false));
    return fromSource(SqfliteSource(db));
  }

  static Future<TimetableDb> fromSource(SqlSource db) async {
    final meta = {
      for (final r in await db.query('SELECT key, value FROM meta')) r['key'] as String: r['value'] as String,
    };
    if (int.tryParse(meta['schema'] ?? '') != supportedSchema) {
      await db.close();
      throw StateError('Unsupported pack schema ${meta['schema']}');
    }
    final web = meta['layout'] == 'web';
    final extras = (meta['extras'] ?? '').split(' ');
    return TimetableDb._(
      db,
      parseYmd(meta['feed_start']!),
      parseYmd(meta['feed_end']!),
      meta['created'] ?? '',
      webLayout: web,
      hasFeatures: extras.contains('features'),
      hasOccupancy: extras.contains('occupancy'),
    );
  }

  Future<void> close() => _db.close();

  static Object? _unpack(Object? blob) => jsonDecode(utf8.decode(const ZLibDecoder().decodeBytes(blob as Uint8List)));

  /// Web layout: all calendars are one compressed block of fixed-width bitsets.
  Future<void> _loadAllServices() async {
    if (_allServicesLoaded) return;
    final rows = await _db.query("SELECT data FROM blobs WHERE name = 'services'");
    final m = _unpack(rows.first['data']) as Map<String, Object?>;
    final width = m['width'] as int;
    final bits = base64Decode(m['bits'] as String);
    final ids = (m['ids'] as List).cast<int>();
    for (final (i, id) in ids.indexed) {
      _services[id] = Uint8List.sublistView(bits, i * width, (i + 1) * width);
    }
    _allServicesLoaded = true;
  }

  Future<void> _loadServices(Iterable<int> ids) async {
    if (webLayout) return _loadAllServices();
    final missing = ids.where((id) => !_services.containsKey(id)).toSet().toList();
    for (var i = 0; i < missing.length; i += 400) {
      final batch = missing.sublist(i, math.min(i + 400, missing.length));
      final rows = await _db.query(
        'SELECT id, bits FROM services WHERE id IN (${List.filled(batch.length, '?').join(',')})',
        batch,
      );
      for (final r in rows) {
        _services[r['id'] as int] = r['bits'] as Uint8List;
      }
    }
  }

  /// Whether the timetable covers [day].
  bool covers(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return !d.isBefore(feedStart) && !d.isAfter(feedEnd);
  }

  bool _runs(int serviceId, DateTime day) {
    final bits = _services[serviceId];
    if (bits == null) return false;
    final i = DateTime.utc(
      day.year,
      day.month,
      day.day,
    ).difference(DateTime.utc(feedStart.year, feedStart.month, feedStart.day)).inDays;
    if (i < 0 || i >= bits.length * 8) return false;
    return bits[i >> 3] & (1 << (i & 7)) != 0;
  }

  // ---------------------------------------------------------------- stops

  Stop _stop(Map<String, Object?> r) => Stop(
    ref: r['ref'] as String,
    name: r['name'] as String,
    lat: (r['lat'] as num).toDouble(),
    lon: (r['lon'] as num).toDouble(),
  );

  /// Stops whose normalized name contains each typed word. Names with the typed words as whole
  /// words come first ("bahnhof enge": Zürich Enge before Engelberg and Mengen), then those that
  /// start with the query, then those where a word starts with a typed one; shorter names first.
  Future<List<Stop>> search(String query, {int limit = 30}) async {
    final q = normalizeName(query);
    if (q.isEmpty) return const [];
    if (webLayout) return _searchWords(q, limit);
    final words = q.split(' ');
    // Short words are more likely still being typed: "zur" means Zürich, not "Zur Au".
    final whole = words.where((w) => w.length > (words.length == 1 ? 3 : 2)).toList();
    String count(String test, int n) => List.filled(n, '($test)').join(' + ');
    final rows = await _db.query(
      'SELECT ref, name, lat, lon FROM stops WHERE ${List.filled(words.length, 'norm LIKE ?').join(' AND ')} '
      'ORDER BY ${whole.isEmpty ? '' : "${count("' ' || norm || ' ' LIKE ?", whole.length)} DESC, "}'
      "norm LIKE ? DESC, ${count("' ' || norm LIKE ?", words.length)} DESC, length(norm), norm LIMIT ?",
      [...words.map((w) => '%$w%'), ...whole.map((w) => '% $w %'), '$q%', ...words.map((w) => '% $w%'), limit],
    );
    return rows.map(_stop).toList();
  }

  /// Web layout: every typed word starts a word of the name, shortest names
  /// first. The longest typed word selects the candidates; one index range.
  Future<List<Stop>> _searchWords(String q, int limit) async {
    final words = q.split(' ')..sort((a, b) => b.length.compareTo(a.length));
    final rows = await _db.query(
      'SELECT DISTINCT ref, name, lat, lon, nlen FROM stop_words WHERE word >= ? AND word < ? '
      '${'AND ref IN (SELECT ref FROM stop_words WHERE word >= ? AND word < ?) ' * (words.length - 1)}'
      'ORDER BY nlen, name LIMIT ?',
      [
        for (final w in words) ...[w, '$w\uffff'],
        limit,
      ],
    );
    return rows.map(_stop).toList();
  }

  Future<Stop?> stopByRef(String ref) async {
    final r = await _db.query('SELECT ref, name, lat, lon FROM stops WHERE ref = ?', [ref]);
    return r.isEmpty ? null : _stop(r.first);
  }

  /// Stops within [radius] metres, nearest first.
  Future<List<Stop>> nearby(double lat, double lon, {double radius = 500, int limit = 30}) async {
    final dLat = radius / 111320.0;
    final dLon = radius / (111320.0 * math.cos(lat * math.pi / 180));
    final rows = webLayout
        ? await _nearbyCells(lat - dLat, lat + dLat, lon - dLon, lon + dLon)
        : await _db.query('SELECT ref, name, lat, lon FROM stops WHERE lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?', [
            lat - dLat,
            lat + dLat,
            lon - dLon,
            lon + dLon,
          ]);
    final stops = [
      for (final r in rows)
        _stop(r).withDistance(distanceMetres(lat, lon, (r['lat'] as num).toDouble(), (r['lon'] as num).toDouble())),
    ].where((s) => s.distance! <= radius).toList()..sort((a, b) => a.distance!.compareTo(b.distance!));
    return stops.take(limit).toList();
  }

  /// Web layout: stops are clustered in 0.02° squares; one range per row of squares.
  Future<List<Map<String, Object?>>> _nearbyCells(double lat0, double lat1, double lon0, double lon1) async {
    const perDegree = 50;
    final out = <Map<String, Object?>>[];
    for (var y = (lat0 * perDegree).floor(); y <= (lat1 * perDegree).floor(); y++) {
      out.addAll(
        await _db.query('SELECT ref, name, lat, lon FROM stop_geo WHERE cell BETWEEN ? AND ?', [
          y * 100000 + (lon0 * perDegree).floor(),
          y * 100000 + (lon1 * perDegree).floor(),
        ]),
      );
    }
    return out;
  }

  // ---------------------------------------------------------------- departures

  /// The web layout's blocks hold each stop's departures only.
  bool get hasArrivals => !webLayout;

  static String _departuresSql(bool features, bool arrivals) {
    final time = arrivals ? 'ps.arr' : 'ps.dep';
    return '''
SELECT t.start + $time AS dep, t.start AS start, t.service_id AS service_id, ps.pattern_id AS pattern_id,
       r.short_name AS line, r.category AS category, r.type AS type, p.headsign AS headsign, r.agency AS agency,
       ps.seq AS seq${features ? ', t.features AS features' : ''}${arrivals ? ', $_originSql AS origin' : ''}
FROM stops s
JOIN pattern_stops ps ON ps.stop_id = s.id
JOIN patterns p ON p.id = ps.pattern_id
JOIN routes r ON r.id = p.route_id
JOIN trips t ON t.pattern_id = ps.pattern_id
WHERE s.ref = ?
  AND t.start BETWEEN ? - $time AND ? - $time
  AND ${arrivals ? 'ps.seq > (SELECT MIN(seq)' : 'ps.board = 1 AND ps.seq < (SELECT MAX(seq)'} FROM pattern_stops x WHERE x.pattern_id = ps.pattern_id)
ORDER BY dep''';
  }

  /// The name of the stop where the pattern starts.
  static const _originSql =
      '(SELECT o.name FROM pattern_stops f JOIN stops o ON o.id = f.stop_id '
      'WHERE f.pattern_id = ps.pattern_id ORDER BY f.seq LIMIT 1)';

  /// Scheduled departures at [stopRef] between [from] and [to] (local time); with [arrivals], what
  /// arrives there (only where [hasArrivals]).
  ///
  /// Trips of the previous service day are included, since GTFS times can
  /// exceed 24:00 (a 25:10 departure belongs to yesterday's service).
  Future<List<Departure>> departures(
    String stopRef,
    DateTime from,
    DateTime to, {
    int limit = 300,
    bool arrivals = false,
  }) async {
    if (arrivals && !hasArrivals) return const [];
    if (webLayout) return _departuresFromBlock(stopRef, from, to, limit);
    final out = <Departure>[];
    final firstDay = DateTime(from.year, from.month, from.day).subtract(const Duration(days: 1));
    for (var day = firstDay; !day.isAfter(to); day = DateTime(day.year, day.month, day.day + 1)) {
      final lo = from.difference(day).inSeconds;
      final hi = to.difference(day).inSeconds;
      if (hi < 0) continue;
      final all = await _db.query(_departuresSql(hasFeatures, arrivals), [stopRef, math.max(lo, 0), hi]);
      await _loadServices(all.map((r) => r['service_id'] as int));
      final rows = [
        for (final r in all)
          if (_runs(r['service_id'] as int, day)) r,
      ];
      if (hasFeatures) await _loadFeatureSets(rows.map((r) => r['features'] as int?).nonNulls);
      // The forecast is for leaving the stop.
      final occupancy = hasOccupancy && !arrivals ? await _occupancy(day, rows) : const <String, String>{};
      for (final r in rows) {
        final secs = r['dep'] as int;
        final levels = occupancy['${r['pattern_id']}|${r['start']}'];
        final seq = r['seq'] as int;
        final level = levels == null || seq >= levels.length ? 0 : int.parse(levels[seq], radix: 16);
        out.add(
          Departure(
            line: r['line'] as String? ?? '',
            category: r['category'] as String?,
            operator: r['agency'] as String?,
            mode: modeForRoute(r['type'] as int? ?? 3, r['category'] as String?),
            destination: r['headsign'] as String? ?? '',
            planned: _at(day, secs),
            offlineTrip: OfflineTripRef(
              patternId: r['pattern_id'] as int,
              tripStart: r['start'] as int,
              serviceDay: day,
            ),
            // The pack has codes only; the board and journey show their texts (featureLabel).
            features: [
              for (final c in _featureSets[r['features']] ?? const <String>[]) TrainFeature(featureCode(c), ''),
            ],
            occupancyFirst: _level(level ~/ 4),
            occupancySecond: _level(level % 4),
            origin: arrivals ? r['origin'] as String? : null,
            arrival: arrivals,
          ),
        );
      }
    }
    out.sort((a, b) => a.planned.compareTo(b.planned));
    return out.take(limit).toList();
  }

  Future<void> _loadFeatureSets(Iterable<int> ids) async {
    if (webLayout) {
      // One small block with all sets.
      if (_featureSets.isNotEmpty) return;
      final rows = await _db.query("SELECT data FROM blobs WHERE name = 'feature_sets'");
      if (rows.isEmpty) return;
      for (final MapEntry(:key, :value) in (_unpack(rows.first['data']) as Map<String, Object?>).entries) {
        _featureSets[int.parse(key)] = (value as String).split(' ');
      }
      return;
    }
    final missing = ids.where((id) => !_featureSets.containsKey(id)).toSet().toList();
    for (var i = 0; i < missing.length; i += 400) {
      final batch = missing.sublist(i, math.min(i + 400, missing.length));
      final rows = await _db.query(
        'SELECT id, codes FROM feature_sets WHERE id IN (${List.filled(batch.length, '?').join(',')})',
        batch,
      );
      for (final r in rows) {
        _featureSets[r['id'] as int] = (r['codes'] as String).split(' ');
      }
    }
  }

  /// The occupancy forecast of [rows] on [day], by "pattern|start": one hex digit per stop.
  Future<Map<String, String>> _occupancy(DateTime day, List<Map<String, Object?>> rows) async {
    final dayIndex = _dayIndex(day);
    final patterns = rows.map((r) => r['pattern_id'] as int).toSet().toList();
    final out = <String, String>{};
    for (var i = 0; i < patterns.length; i += 400) {
      final batch = patterns.sublist(i, math.min(i + 400, patterns.length));
      final found = await _db.query(
        'SELECT pattern_id, start, levels FROM occupancy WHERE day = ? '
        'AND pattern_id IN (${List.filled(batch.length, '?').join(',')})',
        [dayIndex, ...batch],
      );
      for (final r in found) {
        out['${r['pattern_id']}|${r['start']}'] = r['levels'] as String;
      }
    }
    return out;
  }

  /// Days from the feed start to [day].
  int _dayIndex(DateTime day) => DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(feedStart.year, feedStart.month, feedStart.day)).inDays;

  static Occupancy? _level(int v) => switch (v) {
    1 => Occupancy.low,
    2 => Occupancy.medium,
    3 => Occupancy.high,
    _ => null,
  };

  /// Web layout: the stop's block lists, per pattern, the departure offset,
  /// what to display and all trips (start deltas and calendars).
  Future<List<Departure>> _departuresFromBlock(String stopRef, DateTime from, DateTime to, int limit) async {
    var block = _blocks.remove(stopRef);
    if (block == null) {
      final rows = await _db.query(
        'SELECT d.data AS data FROM stops s JOIN stop_departures d ON d.id = s.id WHERE s.ref = ?',
        [stopRef],
      );
      block = rows.isEmpty ? const [] : _unpack(rows.first['data']) as List<Object?>;
    }
    _blocks[stopRef] = block; // most recent last
    if (_blocks.length > 20) _blocks.remove(_blocks.keys.first);
    await _loadAllServices();
    if (hasFeatures) await _loadFeatureSets(const []);

    final out = <Departure>[];
    final firstDay = DateTime(from.year, from.month, from.day).subtract(const Duration(days: 1));
    for (var day = firstDay; !day.isAfter(to); day = DateTime(day.year, day.month, day.day + 1)) {
      final lo = math.max(from.difference(day).inSeconds, 0);
      final hi = to.difference(day).inSeconds;
      if (hi < 0) continue;
      // The day's occupancy forecast when leaving this stop, by "pattern|trip index".
      final occupancy = <String, int>{};
      if (hasOccupancy) {
        final rows = await _db.query(
          'SELECT o.data AS data FROM stops s JOIN stop_occupancy o ON o.id = s.id WHERE s.ref = ? AND o.day = ?',
          [stopRef, _dayIndex(day)],
        );
        for (final o in rows.isEmpty ? const [] : (_unpack(rows.first['data']) as List<Object?>)) {
          final v = o as List<Object?>;
          occupancy['${v[0]}|${v[1]}'] = v[2] as int;
        }
      }
      for (final e in block.cast<List<Object?>>()) {
        final dep = e[1] as int;
        final deltas = e[6] as List<Object?>;
        final services = e[7] as List<Object?>;
        final features = e.length > 9 ? e[9] as List<Object?> : null; // feature set per trip
        var start = 0;
        for (var i = 0; i < deltas.length; i++) {
          start += deltas[i] as int;
          final secs = start + dep;
          if (secs < lo) continue;
          if (secs > hi) break; // starts are sorted
          if (!_runs(services[i] as int, day)) continue;
          final category = e[3] as String?;
          out.add(
            Departure(
              line: e[2] as String? ?? '',
              category: category,
              mode: modeForRoute(e[4] as int? ?? 3, category),
              operator: e.length > 8 ? e[8] as String? : null,
              destination: e[5] as String? ?? '',
              planned: _at(day, secs),
              offlineTrip: OfflineTripRef(patternId: e[0] as int, tripStart: start, serviceDay: day),
              features: [
                for (final c in _featureSets[features?[i]] ?? const <String>[]) TrainFeature(featureCode(c), ''),
              ],
              occupancyFirst: _level((occupancy['${e[0]}|$i'] ?? 0) ~/ 4),
              occupancySecond: _level((occupancy['${e[0]}|$i'] ?? 0) % 4),
            ),
          );
        }
      }
    }
    out.sort((a, b) => a.planned.compareTo(b.planned));
    return out.take(limit).toList();
  }

  /// The lines that depart from each of [refs] (keyed by stop ref), sorted with [StopLine.compare].
  ///
  /// Over the whole timetable period, not one day: the journey view shows where you can change,
  /// as on a network map, and must not drop the night lines on a daytime journey.
  Future<Map<String, List<StopLine>>> linesAt(Iterable<String> refs) async {
    final wanted = refs.toSet().toList();
    if (wanted.isEmpty) return const {};
    final marks = List.filled(wanted.length, '?').join(',');
    final rows = <(String, String?, String?, int?, String?)>[];
    if (webLayout) {
      final found = await _db.query(
        'SELECT s.ref AS ref, l.data AS data FROM stops s JOIN stop_lines l ON l.id = s.id WHERE s.ref IN ($marks)',
        wanted,
      );
      for (final r in found) {
        for (final e in (_unpack(r['data']) as List<Object?>).cast<List<Object?>>()) {
          rows.add((r['ref'] as String, e[0] as String?, e[1] as String?, e[2] as int?, e[3] as String?));
        }
      }
    } else {
      // The same departures the board lists: boarding allowed, not the last stop, and the pattern runs.
      final found = await _db.query('''
SELECT DISTINCT s.ref AS ref, r.short_name AS line, r.category AS category, r.type AS type, r.agency AS agency
FROM stops s
JOIN pattern_stops ps ON ps.stop_id = s.id
JOIN patterns p ON p.id = ps.pattern_id
JOIN routes r ON r.id = p.route_id
WHERE s.ref IN ($marks) AND ps.board = 1
  AND ps.seq < (SELECT MAX(seq) FROM pattern_stops x WHERE x.pattern_id = ps.pattern_id)
  AND EXISTS (SELECT 1 FROM trips t WHERE t.pattern_id = ps.pattern_id)''', wanted);
      for (final r in found) {
        rows.add((
          r['ref'] as String,
          r['line'] as String?,
          r['category'] as String?,
          r['type'] as int?,
          r['agency'] as String?,
        ));
      }
    }
    final out = <String, List<StopLine>>{};
    final seen = <String>{};
    for (final (ref, line, category, type, agency) in rows) {
      if (line == null || line.isEmpty || !seen.add('$ref|$line|$agency')) continue;
      out
          .putIfAbsent(ref, () => [])
          .add(StopLine(line: line, mode: modeForRoute(type ?? 3, category), operator: agency));
    }
    for (final l in out.values) {
      l.sort(StopLine.compare);
    }
    return out;
  }

  /// The ways [line] leaves [stop], each with all its trips over the whole timetable period.
  Future<List<LineDirection>> lineDirections(Stop stop, String line) async {
    final found = await _leaving(stop.ref, line);
    if (found.isEmpty) return const [];
    final calls = await _patternCalls({for (final (id, _) in found.keys) id}.toList());
    final patterns = <LinePattern>[
      for (final MapEntry(key: (id, dep), value: f) in found.entries)
        if (calls[id] case final all?)
          if (all.indexWhere((c) => c.$1.ref == stop.ref && c.$3 == dep) case final i when i >= 0)
            LinePattern(
              id: id,
              headsign: f.headsign,
              operator: f.agency,
              mode: modeForRoute(f.type, f.category),
              stops: [(all[i].$1, dep), for (final c in all.skip(i + 1)) (c.$1, c.$2)],
              trips: [for (final (start, service) in f.trips) (start + dep, _services[service] ?? Uint8List(0))],
            ),
    ];
    return directionsOf(stop, line, await _joinParts(patterns, line), feedStart: feedStart, feedEnd: feedEnd);
  }

  /// The feed cuts some trains in two, passengers stay seated: the S24 to Thayngen ends in Schaffhausen,
  /// where another S24 goes on; the S7 to Luzern goes on from Wolhusen as part of the RE7; the S5 to
  /// "Neuchâtel | Avenches" is divided in Kerzers. Where a trip ends short of its destination, the stops
  /// of what leaves for there within 20 minutes are added: under the same line, or for
  /// trains under any.
  Future<List<LinePattern>> _joinParts(List<LinePattern> patterns, String line) async {
    List<String> missing(LinePattern p) => [
      if (p.second == null)
        for (final to in p.headsign.split(' | '))
          if (to.isNotEmpty && to != p.stops.last.$1.name) to,
    ];
    var out = patterns;
    for (var part = 0; part < 2; part++) {
      final wanted = <String, Set<String>>{}; // stop -> destinations
      for (final p in out) {
        final to = missing(p);
        if (to.isNotEmpty) (wanted[p.stops.last.$1.ref] ??= {}).addAll(to);
      }
      if (wanted.isEmpty) break;
      final next = <String, List<_Part>>{}; // stop>destination
      for (final MapEntry(key: ref, value: to) in wanted.entries) {
        for (final (headsign, n) in await _partsTo(ref, line, to)) {
          (next['$ref>$headsign'] ??= []).add(n);
        }
      }
      out = [
        for (final p in out) _joined(p, [for (final to in missing(p)) next['${p.stops.last.$1.ref}>$to'] ?? const []]),
      ];
    }
    return out;
  }

  /// What leaves [ref] for one of [to], each with that destination.
  Future<List<(String, _Part)>> _partsTo(String ref, String line, Set<String> to) async {
    final leaving = await _leaving(ref, null, to: to);
    final calls = await _patternCalls({for (final (id, _) in leaving.keys) id}.toList());
    return [
      for (final MapEntry(key: (id, dep), value: f) in leaving.entries)
        if (calls[id] case final all?)
          if (all.indexWhere((c) => c.$1.ref == ref && c.$3 == dep) case final i when i >= 0)
            (
              f.headsign,
              _Part(_plain(f.line) == _plain(line), modeForRoute(f.type, f.category), dep, all.sublist(i), f.trips),
            ),
    ];
  }

  /// [p] with the stops of its next part, and of a second one where it is divided.
  LinePattern _joined(LinePattern p, List<List<_Part>> next) {
    final ways = [for (final n in next) ?_onward(p, n)];
    if (ways.isEmpty) return p;
    return LinePattern(
      id: p.id,
      headsign: p.headsign,
      operator: p.operator,
      mode: p.mode,
      stops: [...p.stops, ...ways.first],
      trips: p.trips,
      second: ways.length < 2 ? null : [...p.stops, ...ways[1]],
    );
  }

  /// The stops after [p]'s last one, on the part that leaves soonest after one of its trips.
  List<(Stop, int)>? _onward(LinePattern p, List<_Part> next) {
    final from = p.stops.first.$2, ride = p.stops.last.$2 - from;
    bool train(TransportMode m) => m == TransportMode.train || m == TransportMode.suburban;
    final same = next.where((n) => n.sameLine).toList();
    final other = [
      if (train(p.mode))
        for (final n in next)
          if (!n.sameLine && train(n.mode)) n,
    ];
    for (final parts in [same, other]) {
      for (final (leaves, days) in p.trips) {
        (int, _Part)? best;
        for (final n in parts) {
          for (final (start, service) in n.trips) {
            final wait = start + n.dep - leaves - ride;
            if (wait < 0 || wait > 1200 || (best != null && wait >= best.$1)) continue;
            final runs = _services[service];
            if (runs != null && _shareDay(days, runs)) best = (wait, n);
          }
        }
        if (best case (final wait, final n)) {
          return [for (final c in n.calls.skip(1)) (c.$1, from + ride + wait + c.$2 - n.dep)];
        }
      }
    }
    return null;
  }

  static bool _shareDay(Uint8List a, Uint8List b) {
    for (var i = 0; i < a.length && i < b.length; i++) {
      if (a[i] & b[i] != 0) return true;
    }
    return false;
  }

  // Live data writes "IC 8", the pack "IC8".
  static String _plain(String? s) => (s ?? '').replaceAll(' ', '');

  /// What leaves [ref] as [line] (null: any line), only to the destinations [to] if given, by pattern and
  /// departure offset; the calendars are loaded.
  Future<Map<(int, int), _Leaving>> _leaving(String ref, String? line, {Set<String>? to}) async {
    final found = <(int, int), _Leaving>{};
    if (webLayout) {
      final rows = await _db.query(
        'SELECT d.data AS data FROM stops s JOIN stop_departures d ON d.id = s.id WHERE s.ref = ?',
        [ref],
      );
      for (final e in (rows.isEmpty ? const [] : _unpack(rows.first['data']) as List<Object?>).cast<List<Object?>>()) {
        if (line != null && _plain(e[2] as String?) != _plain(line)) continue;
        if (to != null && !to.contains(e[5])) continue;
        final trips = <(int, int)>[];
        var start = 0;
        for (final (i, delta) in (e[6] as List).cast<int>().indexed) {
          trips.add((start += delta, (e[7] as List)[i] as int));
        }
        found[(e[0] as int, e[1] as int)] = (
          line: e[2] as String? ?? '',
          headsign: e[5] as String? ?? '',
          agency: e.length > 8 ? e[8] as String? : null,
          type: e[4] as int? ?? 3,
          category: e[3] as String?,
          trips: trips,
        );
      }
    } else {
      final rows = await _db.query(
        '''
SELECT ps.pattern_id AS pattern_id, ps.dep AS dep, t.start AS start, t.service_id AS service_id,
       p.headsign AS headsign, r.agency AS agency, r.type AS type, r.category AS category, r.short_name AS line
FROM stops s
JOIN pattern_stops ps ON ps.stop_id = s.id
JOIN patterns p ON p.id = ps.pattern_id
JOIN routes r ON r.id = p.route_id
JOIN trips t ON t.pattern_id = ps.pattern_id
WHERE s.ref = ? AND ps.board = 1
  ${line == null ? '' : "AND REPLACE(r.short_name, ' ', '') = ?"}
  ${to == null ? '' : 'AND p.headsign IN (${List.filled(to.length, '?').join(',')})'}
  AND ps.seq < (SELECT MAX(seq) FROM pattern_stops x WHERE x.pattern_id = ps.pattern_id)''',
        [ref, if (line != null) _plain(line), ...?to],
      );
      for (final r in rows) {
        final key = (r['pattern_id'] as int, r['dep'] as int);
        found
            .putIfAbsent(
              key,
              () => (
                line: r['line'] as String? ?? '',
                headsign: r['headsign'] as String? ?? '',
                agency: r['agency'] as String?,
                type: r['type'] as int? ?? 3,
                category: r['category'] as String?,
                trips: [],
              ),
            )
            .trips
            .add((r['start'] as int, r['service_id'] as int));
      }
    }
    await _loadServices({
      for (final f in found.values)
        for (final (_, service) in f.trips) service,
    });
    return found;
  }

  /// The stops of several patterns with arrival and departure in seconds after the trip's start.
  Future<Map<int, List<(Stop, int, int)>>> _patternCalls(List<int> ids) async {
    final out = <int, List<(Stop, int, int)>>{};
    for (var i = 0; i < ids.length; i += 400) {
      final batch = ids.sublist(i, math.min(i + 400, ids.length));
      final marks = List.filled(batch.length, '?').join(',');
      if (webLayout) {
        for (final r in await _db.query('SELECT id, data FROM pattern_calls WHERE id IN ($marks)', batch)) {
          out[r['id'] as int] = [
            for (final c in (_unpack(r['data']) as List).cast<List<Object?>>())
              (
                Stop(
                  ref: c[0] as String,
                  name: c[1] as String,
                  lat: (c[2] as num).toDouble(),
                  lon: (c[3] as num).toDouble(),
                ),
                c[4] as int,
                c[5] as int,
              ),
          ];
        }
      } else {
        final rows = await _db.query('''
SELECT ps.pattern_id AS id, s.ref, s.name, s.lat, s.lon, ps.arr, ps.dep FROM pattern_stops ps
JOIN stops s ON s.id = ps.stop_id WHERE ps.pattern_id IN ($marks) ORDER BY ps.pattern_id, ps.seq''', batch);
        for (final r in rows) {
          (out[r['id'] as int] ??= []).add((_stop(r), r['arr'] as int, r['dep'] as int));
        }
      }
    }
    return out;
  }

  /// All stops of an offline trip.
  Future<TripDetails> trip(OfflineTripRef t) async {
    if (webLayout) {
      final rows = await _db.query('SELECT data FROM pattern_calls WHERE id = ?', [t.patternId]);
      final calls = rows.isEmpty ? const <Object?>[] : _unpack(rows.first['data']) as List<Object?>;
      return TripDetails(
        source: DataSource.offline,
        calls: [
          for (final (i, c) in calls.cast<List<Object?>>().indexed)
            TripCall(
              stop: Stop(
                ref: c[0] as String,
                name: c[1] as String,
                lat: (c[2] as num).toDouble(),
                lon: (c[3] as num).toDouble(),
              ),
              plannedArrival: i == 0 ? null : _at(t.serviceDay, t.tripStart + (c[4] as int)),
              plannedDeparture: i == calls.length - 1 ? null : _at(t.serviceDay, t.tripStart + (c[5] as int)),
            ),
        ],
      );
    }
    final rows = await _db.query(
      '''
SELECT s.ref, s.name, s.lat, s.lon, ps.arr, ps.dep FROM pattern_stops ps JOIN stops s ON s.id = ps.stop_id
WHERE ps.pattern_id = ? ORDER BY ps.seq''',
      [t.patternId],
    );
    final calls = [for (final r in rows) (_stop(r), r['arr'] as int, r['dep'] as int)];
    calls.addAll(await _restOf(t, calls));
    return TripDetails(
      source: DataSource.offline,
      calls: [
        for (final (i, (stop, arr, dep)) in calls.indexed)
          TripCall(
            stop: stop,
            plannedArrival: i == 0 ? null : _at(t.serviceDay, t.tripStart + arr),
            plannedDeparture: i == calls.length - 1 ? null : _at(t.serviceDay, t.tripStart + dep),
          ),
      ],
    );
  }

  /// The stops after the last of [calls] on a train the feed cuts in two (see [_joinParts]); none where it
  /// is divided, as the journey is one list.
  Future<List<(Stop, int, int)>> _restOf(OfflineTripRef t, List<(Stop, int, int)> calls) async {
    if (calls.isEmpty) return const [];
    final r = (await _db.query(
      'SELECT p.headsign AS headsign, r.short_name AS line, r.type AS type, r.category AS category '
      'FROM patterns p JOIN routes r ON r.id = p.route_id WHERE p.id = ?',
      [t.patternId],
    )).first;
    final to = r['headsign'] as String? ?? '';
    if (to.isEmpty || to.contains(' | ') || to == calls.last.$1.name) return const [];
    final running = [
      for (final n in await _partsTo(calls.last.$1.ref, r['line'] as String? ?? '', {to}))
        n.$2.running((service) => _runs(service, t.serviceDay)),
    ];
    final whole = _onward(
      LinePattern(
        id: t.patternId,
        headsign: to,
        operator: null,
        mode: modeForRoute(r['type'] as int? ?? 3, r['category'] as String?),
        stops: [(calls.first.$1, 0), (calls.last.$1, calls.last.$2)],
        trips: [(t.tripStart, _everyDay)],
      ),
      running,
    );
    // Where the two meet, the second part's departure is not known here: the arrival stands for both.
    return [for (final (stop, at) in whole ?? const <(Stop, int)>[]) (stop, at, at)];
  }

  static final _everyDay = Uint8List(64)..fillRange(0, 64, 255);

  /// Seconds after "noon minus 12 h" of [day], as GTFS defines it; this keeps
  /// DST-change days correct.
  static DateTime _at(DateTime day, int seconds) =>
      DateTime(day.year, day.month, day.day, 12).subtract(const Duration(hours: 12)).add(Duration(seconds: seconds));
}

/// Trips of one pattern leaving a stop: each as (trip start, service).
typedef _Leaving = ({String line, String headsign, String? agency, int type, String? category, List<(int, int)> trips});

/// What may take on a train that ends short of its destination: calls as (stop, arrival, departure).
class _Part {
  const _Part(this.sameLine, this.mode, this.dep, this.calls, this.trips);
  final bool sameLine;
  final TransportMode mode;
  final int dep;
  final List<(Stop, int, int)> calls;
  final List<(int, int)> trips;

  /// Only the trips whose service [runs].
  _Part running(bool Function(int service) runs) => _Part(sameLine, mode, dep, calls, [
    for (final t in trips)
      if (runs(t.$2)) t,
  ]);
}

/// An HRDF attribute code as OJP names it: "WR" -> "A__WR", "R" -> "A___R".
String featureCode(String hrdf) => 'A_${hrdf.padLeft(3, '_')}';

/// Extended GTFS route types (used by the Swiss feed) and basic ones.
TransportMode modeForRoute(int type, String? category) {
  final c = category?.toUpperCase();
  if (c == 'S' || c == 'SN') return TransportMode.suburban;
  if (type == 2 || (type >= 100 && type < 200)) return TransportMode.train;
  if (type == 1 || (type >= 400 && type < 500)) return TransportMode.metro;
  if (type == 0 || (type >= 900 && type < 1000)) return TransportMode.tram;
  if (type == 3 || (type >= 200 && type < 300) || (type >= 700 && type < 800)) return TransportMode.bus;
  if (type == 4 || (type >= 1000 && type < 1300)) return TransportMode.ship;
  if (type == 5 || type == 6 || type == 7 || (type >= 1300 && type < 1500)) return TransportMode.cableway;
  return TransportMode.other;
}

DateTime parseYmd(String s) =>
    DateTime(int.parse(s.substring(0, 4)), int.parse(s.substring(4, 6)), int.parse(s.substring(6, 8)));

double distanceMetres(double lat1, double lon1, double lat2, double lon2) {
  const r = 6371000.0;
  final p1 = lat1 * math.pi / 180, p2 = lat2 * math.pi / 180;
  final dp = (lat2 - lat1) * math.pi / 180, dl = (lon2 - lon1) * math.pi / 180;
  final a = math.sin(dp / 2) * math.sin(dp / 2) + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  return 2 * r * math.asin(math.sqrt(a));
}
