/// Read-only access to the offline timetable pack built by `pipeline/build_packs.py`.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../models.dart';
import '../util/text.dart';

const supportedSchema = 2;

class TimetableDb {
  TimetableDb._(this._db, this.feedStart, this.feedEnd, this.created);

  final Database _db;
  final DateTime feedStart;
  final DateTime feedEnd;
  final String created;
  final Map<int, Uint8List> _services = {};

  static Future<TimetableDb> open(String path, {required DatabaseFactory factory}) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        readOnly: true,
        // On the web all connections share one SQLite instance, which requires singleInstance.
        singleInstance: kIsWeb,
      ),
    );
    final meta = {
      for (final r in await db.rawQuery('SELECT key, value FROM meta')) r['key'] as String: r['value'] as String,
    };
    if (int.tryParse(meta['schema'] ?? '') != supportedSchema) {
      await db.close();
      throw StateError('Unsupported pack schema ${meta['schema']}');
    }
    final t = TimetableDb._(db, parseYmd(meta['feed_start']!), parseYmd(meta['feed_end']!), meta['created'] ?? '');
    for (final r in await db.rawQuery('SELECT id, bits FROM services')) {
      t._services[r['id'] as int] = r['bits'] as Uint8List;
    }
    return t;
  }

  Future<void> close() => _db.close();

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

  /// Stops whose normalized name starts with the query, or contains each word of it.
  Future<List<Stop>> search(String query, {int limit = 30}) async {
    final q = normalizeName(query);
    if (q.isEmpty) return const [];
    final prefix = await _db.rawQuery(
      'SELECT ref, name, lat, lon FROM stops WHERE norm >= ? AND norm < ? ORDER BY length(norm) LIMIT ?',
      [q, '$q￿', limit],
    );
    final seen = {for (final r in prefix) r['ref']};
    final words = q.split(' ');
    final rest = await _db.rawQuery(
      'SELECT ref, name, lat, lon FROM stops WHERE ${List.filled(words.length, 'norm LIKE ?').join(' AND ')} '
      'ORDER BY length(norm) LIMIT ?',
      [...words.map((w) => '%$w%'), limit],
    );
    return [...prefix.map(_stop), ...rest.where((r) => !seen.contains(r['ref'])).map(_stop)].take(limit).toList();
  }

  Future<Stop?> stopByRef(String ref) async {
    final r = await _db.rawQuery('SELECT ref, name, lat, lon FROM stops WHERE ref = ?', [ref]);
    return r.isEmpty ? null : _stop(r.first);
  }

  /// Stops within [radius] metres, nearest first.
  Future<List<Stop>> nearby(double lat, double lon, {double radius = 500, int limit = 30}) async {
    final dLat = radius / 111320.0;
    final dLon = radius / (111320.0 * math.cos(lat * math.pi / 180));
    final rows = await _db.rawQuery(
      'SELECT ref, name, lat, lon FROM stops WHERE lat BETWEEN ? AND ? AND lon BETWEEN ? AND ?',
      [lat - dLat, lat + dLat, lon - dLon, lon + dLon],
    );
    final stops = [
      for (final r in rows)
        _stop(r).withDistance(distanceMetres(lat, lon, (r['lat'] as num).toDouble(), (r['lon'] as num).toDouble())),
    ].where((s) => s.distance! <= radius).toList()..sort((a, b) => a.distance!.compareTo(b.distance!));
    return stops.take(limit).toList();
  }

  // ---------------------------------------------------------------- departures

  static const _departuresSql = '''
SELECT t.start + ps.dep AS dep, t.start AS start, t.service_id AS service_id, ps.pattern_id AS pattern_id,
       r.short_name AS line, r.category AS category, r.type AS type, p.headsign AS headsign
FROM stops s
JOIN pattern_stops ps ON ps.stop_id = s.id
JOIN patterns p ON p.id = ps.pattern_id
JOIN routes r ON r.id = p.route_id
JOIN trips t ON t.pattern_id = ps.pattern_id
WHERE s.ref = ? AND ps.board = 1
  AND t.start BETWEEN ? - ps.dep AND ? - ps.dep
  AND ps.seq < (SELECT MAX(seq) FROM pattern_stops x WHERE x.pattern_id = ps.pattern_id)
ORDER BY dep''';

  /// Scheduled departures at [stopRef] between [from] and [to] (local time).
  ///
  /// Trips of the previous service day are included, since GTFS times can
  /// exceed 24:00 (a 25:10 departure belongs to yesterday's service).
  Future<List<Departure>> departures(String stopRef, DateTime from, DateTime to, {int limit = 300}) async {
    final out = <Departure>[];
    final firstDay = DateTime(from.year, from.month, from.day).subtract(const Duration(days: 1));
    for (var day = firstDay; !day.isAfter(to); day = DateTime(day.year, day.month, day.day + 1)) {
      final lo = from.difference(day).inSeconds;
      final hi = to.difference(day).inSeconds;
      if (hi < 0) continue;
      final rows = await _db.rawQuery(_departuresSql, [stopRef, math.max(lo, 0), hi]);
      for (final r in rows) {
        if (!_runs(r['service_id'] as int, day)) continue;
        final secs = r['dep'] as int;
        out.add(
          Departure(
            line: r['line'] as String? ?? '',
            category: r['category'] as String?,
            mode: modeForRoute(r['type'] as int? ?? 3, r['category'] as String?),
            destination: r['headsign'] as String? ?? '',
            planned: _at(day, secs),
            offlineTrip: OfflineTripRef(
              patternId: r['pattern_id'] as int,
              tripStart: r['start'] as int,
              serviceDay: day,
            ),
          ),
        );
      }
    }
    out.sort((a, b) => a.planned.compareTo(b.planned));
    return out.take(limit).toList();
  }

  /// All stops of an offline trip.
  Future<TripDetails> trip(OfflineTripRef t) async {
    final rows = await _db.rawQuery(
      '''
SELECT s.ref, s.name, s.lat, s.lon, ps.arr, ps.dep FROM pattern_stops ps JOIN stops s ON s.id = ps.stop_id
WHERE ps.pattern_id = ? ORDER BY ps.seq''',
      [t.patternId],
    );
    return TripDetails(
      source: DataSource.offline,
      calls: [
        for (final (i, r) in rows.indexed)
          TripCall(
            stop: _stop(r),
            plannedArrival: i == 0 ? null : _at(t.serviceDay, t.tripStart + (r['arr'] as int)),
            plannedDeparture: i == rows.length - 1 ? null : _at(t.serviceDay, t.tripStart + (r['dep'] as int)),
          ),
      ],
    );
  }

  /// Seconds after "noon minus 12 h" of [day], as GTFS defines it; this keeps
  /// DST-change days correct.
  static DateTime _at(DateTime day, int seconds) =>
      DateTime(day.year, day.month, day.day, 12).subtract(const Duration(hours: 12)).add(Duration(seconds: seconds));
}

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
