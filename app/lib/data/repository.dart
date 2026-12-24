/// Single entry point for the UI: live data when online, offline timetable otherwise.
///
/// API calls are limited (free plan: 50 per minute, 20 000 per day per key),
/// so live answers are cached briefly and shared between screens, and long
/// look-ahead windows are filled from the offline timetable.
library;

import 'package:flutter/foundation.dart';

import 'dart:async';

import '../models.dart';
import 'cache.dart';
import 'formation.dart';
import 'ojp_client.dart';
import 'pack_manager.dart';
import 'settings_store.dart';
import 'stop_timetable.dart';
import 'timetable_db.dart';
import '../util/text.dart';
import '../l10n/l10n.dart';

abstract class TransitRepository {
  /// [refresh] skips the cache (pull to refresh); [arrivals] asks for what arrives instead.
  Future<DepartureBoard> departures(Stop stop, {DateTime? from, Duration window, bool refresh, bool arrivals});

  /// The stops of [d]'s journey; [at] is the stop the departure was seen at.
  Future<TripDetails> trip(Departure d, {Stop? at});
  Future<List<Stop>> search(String query);
  Future<List<Stop>> nearby(double lat, double lon, {double radius});

  /// Other stops within [radius] of [stop], nearest first: where to change,
  /// e.g. from the bus stop "Winterthur, Hauptbahnhof" to the station "Winterthur".
  Future<List<Stop>> around(Stop stop, {double radius});

  /// The lines departing from each of [stops], keyed by stop ref; empty without an offline timetable.
  Future<Map<String, List<StopLine>>> linesAt(List<Stop> stops);

  /// The ways [line] leaves [stop] with all their trips, the main ones first; empty without a timetable.
  Future<List<LineDirection>> lineDirections(Stop stop, String line);

  /// The coaches of a train ([Formation.none] for other vehicles, or when nobody publishes them).
  Future<Formation> formation(Departure d);
  bool get hasOfflineData;
}

class DefaultRepository implements TransitRepository {
  DefaultRepository(
    this.packs,
    this.settings, {
    OjpClient Function(String token, String? endpoint)? clientFactory,
    FormationClient Function(String proxy)? formationClient,
    DateTime Function()? clock,
    bool? liveLookupsFirst,
  }) : liveLookupsFirst = liveLookupsFirst ?? kIsWeb,
       _clientFactory = clientFactory ?? ((t, e) => e == null ? OjpClient(token: t) : OjpClient(token: t, endpoint: e)),
       _formationClient = formationClient ?? ((p) => FormationClient(proxy: p)),
       _clock = clock ?? DateTime.now {
    _boards = TtlCache(ttl: liveTtl, maxEntries: 30, clock: _clock);
    _trips = TtlCache(ttl: const Duration(seconds: 60), maxEntries: 20, clock: _clock);
    _searches = TtlCache(ttl: const Duration(minutes: 10), maxEntries: 50, clock: _clock);
    _nearby = TtlCache(ttl: const Duration(minutes: 10), maxEntries: 20, clock: _clock);
    // The proxy keeps formations 2 min as well; they change when the operator re-plans a train.
    _formations = TtlCache(ttl: const Duration(minutes: 2), maxEntries: 20, clock: _clock);
  }

  /// How long a live answer is reused. Real-time predictions change slowly
  /// enough that 30 s is not noticeable; it matches the board's refresh period.
  static const liveTtl = Duration(seconds: 30);

  /// Departures fetched per live request. Real-time matters for the next
  /// hour or so; later departures come from the offline timetable when installed.
  static const liveCount = 40;

  final PackManager packs;
  final SettingsStore settings;

  /// Search and nearby ask the live server before the timetable. On the web the timetable is read
  /// from the server copy one small piece per round trip, so a search there takes seconds, while
  /// the live server answers it in one request.
  final bool liveLookupsFirst;
  final OjpClient Function(String token, String? endpoint) _clientFactory;
  final DateTime Function() _clock;
  final FormationClient Function(String proxy) _formationClient;
  late final TtlCache<String, Formation> _formations;
  late final TtlCache<String, StopEventResult> _boards;
  late final TtlCache<String, TripDetails> _trips;
  late final TtlCache<String, List<Stop>> _searches;
  late final TtlCache<String, List<Stop>> _nearby;
  OjpClient? _client;
  String? _clientToken;

  /// Number of API requests made; shown in debug builds and used by tests.
  int apiCalls = 0;

  OjpClient? get _ojp {
    final source = settings.liveSource;
    if (source == null) return null;
    final id = '${source.endpoint}|${source.token}';
    if (_clientToken != id) {
      _client?.close();
      _client = _clientFactory(source.token, source.endpoint);
      _clientToken = id;
      for (final c in [_boards, _trips, _searches, _nearby]) {
        c.clear();
      }
    }
    return _client;
  }

  @override
  bool get hasOfflineData => packs.db != null;

  /// Live departures if possible; otherwise the offline timetable.
  ///
  /// [window] is how far ahead to look (the original app used 2 h, then
  /// offered 10 h and 24 h when nothing was found).
  @override
  Future<DepartureBoard> departures(
    Stop stop, {
    DateTime? from,
    Duration window = const Duration(hours: 2),
    bool refresh = false,
    bool arrivals = false,
  }) async {
    final start = from ?? _clock().subtract(const Duration(minutes: 1));
    final end = start.add(window);
    var db = await packs.timetable();
    // The web's timetable lists departures only.
    final noArrivals = arrivals && db != null && !db.hasArrivals;
    if (noArrivals) db = null;
    String? onlineError;
    final ojp = _ojp;
    if (ojp != null) {
      // Without an offline timetable, a long window needs more live results.
      final count = db == null && window.inHours >= 10 ? 120 : liveCount;
      // "Now" requests share one entry per stop, whatever the exact second.
      final key = '${stop.ref}|$count|${from?.toIso8601String() ?? 'now'}${arrivals ? '|arr' : ''}';
      if (refresh) _boards.invalidate(key);
      try {
        final r = await _boards.get(key, () async {
          apiCalls++;
          final first = await ojp.departures(stop.ref, from: start, limit: count, arrivals: arrivals);
          // A dispatch copy can only be matched to its trip by the trip's planned start,
          // which comes with the previous stops: ask once more, only for such boards.
          if (!first.departures.any(isDispatchCopy)) return first;
          apiCalls++;
          return ojp.departures(stop.ref, from: start, limit: count, withStart: true, arrivals: arrivals);
        });
        var deps = dropDuplicateTrips(r.departures)
            .where((d) => !d.effective.isBefore(start) && !d.planned.isAfter(end))
            .toList();
        // Fill the rest of the window from the timetable, without another request.
        if (db != null && r.departures.length >= count) {
          final lastLive = r.departures.map((d) => d.planned).reduce((a, b) => a.isAfter(b) ? a : b);
          if (lastLive.isBefore(end)) {
            final later = await db.departures(
              stop.ref,
              lastLive.add(const Duration(seconds: 1)),
              end,
              arrivals: arrivals,
            );
            deps = [...deps, ...later];
          }
        }
        return boardWithSituations(stop, deps, r.situations.values);
      } on OjpException catch (e) {
        onlineError = e.unauthorized ? t.errApiKeyRejected : e.message;
      }
    } else {
      onlineError = kIsWeb ? t.errWebTimetableOnly : t.errNoApiKey;
    }
    if (db == null) {
      if (noArrivals) onlineError = t.arrivalsNeedLive;
      return DepartureBoard(stop: stop, departures: const [], source: DataSource.none, onlineError: onlineError);
    }
    try {
      return DepartureBoard(
        stop: stop,
        departures: await db.departures(stop.ref, start, end, arrivals: arrivals),
        source: DataSource.offline,
        onlineError: onlineError,
      );
    } catch (_) {
      // Only the server copy fails like this: not downloaded and no connection.
      return DepartureBoard(
        stop: stop,
        departures: const [],
        source: DataSource.none,
        onlineError: t.errNoConnectionNoPack,
      );
    }
  }

  @override
  Future<TripDetails> trip(Departure d, {Stop? at}) async {
    final ojp = _ojp;
    if (ojp != null && d.journeyRef != null && d.operatingDay != null) {
      Future<TripDetails?> attempt(String key, Future<TripDetails> Function() load) async {
        try {
          final t = await _trips.get(key, () {
            apiCalls++;
            return load();
          });
          return t.calls.isEmpty ? null : t;
        } on OjpException {
          return null;
        }
      }

      // 1. The journey itself, with its live times.
      final own = await attempt(
        '${d.journeyRef}|${d.operatingDay}',
        () => ojp.tripInfo(d.journeyRef!, d.operatingDay!),
      );
      if (own != null) return own;
      // 2. The dispatch copy of a trip has no stops in the journey request, but the
      //    departures at [at] list them, with live times at every stop.
      if (at != null) {
        final seen = await attempt(
          '${d.journeyRef}|${at.ref}${d.arrival ? '|arr' : ''}',
          () => ojp.tripAtStop(at.ref, d.journeyRef!, d.planned, arrival: d.arrival),
        );
        if (seen != null) return seen;
      }
      // 3. A merged copy's stops (timetable times), with this departure's delay carried on.
      for (final ref in d.copyRefs) {
        final copy = await attempt('$ref|${d.operatingDay}', () => ojp.tripInfo(ref, d.operatingDay!));
        if (copy != null) return withDelay(copy, d);
      }
    }
    final db = await packs.timetable();
    if (d.offlineTrip != null && db != null) {
      try {
        return await db.trip(d.offlineTrip!);
      } catch (_) {
        // server copy unreachable
      }
    }
    return const TripDetails(calls: [], source: DataSource.none);
  }

  /// Offline search is instant and free; OJP is only the fallback (on the web, the other way round).
  @override
  Future<List<Stop>> search(String query) async {
    if (liveLookupsFirst) {
      final live = await _liveSearch(query);
      if (live.isNotEmpty) return live;
    }
    final db = await packs.timetable();
    if (db != null) {
      try {
        final r = await db.search(query);
        if (r.isNotEmpty) return r;
      } catch (_) {
        // server copy unreachable: try OJP
      }
    }
    return liveLookupsFirst ? const [] : _liveSearch(query);
  }

  Future<List<Stop>> _liveSearch(String query) async {
    final ojp = _ojp;
    if (ojp == null) return const [];
    try {
      return await _searches.get(query.trim().toLowerCase(), () {
        apiCalls++;
        return ojp.searchStops(query);
      });
    } on OjpException {
      return const [];
    }
  }

  /// Lines per stop ref, for as long as the same timetable is open (a new pack starts afresh).
  final Map<String, List<StopLine>> _stopLines = {};
  TimetableDb? _stopLinesDb;

  @override
  Future<Map<String, List<StopLine>>> linesAt(List<Stop> stops) async {
    final TimetableDb? db;
    try {
      db = await packs.timetable();
    } catch (_) {
      return const {};
    }
    if (db == null) return const {};
    if (!identical(db, _stopLinesDb)) {
      _stopLines.clear();
      _stopLinesDb = db;
    }
    final missing = [
      for (final s in stops)
        if (!_stopLines.containsKey(s.ref)) s.ref,
    ];
    if (missing.isNotEmpty) {
      try {
        final found = await db.linesAt(missing);
        if (_stopLines.length > 2000) _stopLines.clear();
        for (final ref in missing) {
          _stopLines[ref] = found[ref] ?? const [];
        }
      } catch (_) {
        return const {}; // web copy unreachable, or a pack from before stop_lines existed
      }
    }
    return {for (final s in stops) s.ref: _stopLines[s.ref] ?? const []};
  }

  @override
  Future<List<LineDirection>> lineDirections(Stop stop, String line) async =>
      await (await packs.timetable())?.lineDirections(stop, line) ?? const [];

  @override
  Future<Formation> formation(Departure d) async {
    final journey = d.journeyRef, day = d.operatingDay, proxy = settings.formationProxy;
    // Only Takto's own server knows formations, and only of trains.
    if (journey == null || day == null || proxy.isEmpty) return Formation.none;
    if (d.mode != TransportMode.train && d.mode != TransportMode.suburban) return Formation.none;
    return _formations.get('$journey|$day', () => _formationClient(proxy).fetch(journey, day));
  }

  @override
  Future<List<Stop>> around(Stop stop, {double radius = 400}) async {
    var (lat, lon) = (stop.lat, stop.lon);
    if (lat == null || lon == null) {
      // Stops from live data may come without a position: look it up in the timetable.
      try {
        final s = await (await packs.timetable())?.stopByRef(stop.ref);
        (lat, lon) = (s?.lat, s?.lon);
      } catch (_) {}
    }
    if (lat == null || lon == null) return const [];
    final stops = await nearby(lat, lon, radius: radius);
    return stops.where((s) => s.ref != stop.ref).toList();
  }

  @override
  Future<List<Stop>> nearby(double lat, double lon, {double radius = 500}) async {
    if (liveLookupsFirst) {
      final live = await _liveNearby(lat, lon, radius);
      if (live.isNotEmpty) return live;
    }
    final db = await packs.timetable();
    if (db != null) {
      try {
        return await db.nearby(lat, lon, radius: radius);
      } catch (_) {
        // server copy unreachable: try OJP
      }
    }
    return liveLookupsFirst ? const [] : _liveNearby(lat, lon, radius);
  }

  Future<List<Stop>> _liveNearby(double lat, double lon, double radius) async {
    final ojp = _ojp;
    if (ojp == null) return const [];
    // Positions rounded to about 100 m share a cache entry.
    final key = '${lat.toStringAsFixed(3)},${lon.toStringAsFixed(3)},${radius.round()}';
    try {
      return await _nearby.get(key, () {
        apiCalls++;
        return ojp.nearbyStops(lat, lon, radius: radius.round());
      });
    } on OjpException {
      return const [];
    }
  }
}

/// Builds a live board and decides where each alert is shown.
///
/// The server attaches some alerts to every departure of a stop (seen at
/// Zürich HB). An alert on at least half of the departures, or on none of
/// them, concerns the stop: it is shown once at the top instead of on each row.
/// A copy of a trip from the operator's dispatch system (PostAuto): live times,
/// but no run number and a journey id of its own.
bool isDispatchCopy(Departure d) => (d.journeyRef ?? '').contains('itcs-dispo');

/// OJP may list one trip several times, from different sources: the timetable
/// (journey id with ":plan:"), the operator, and the operator's dispatch system
/// (":itcs-dispo:", the one with the live time), e.g. PostAuto 217 at Merenschwand
/// after the December 2026 timetable change. Of each trip only the best copy is
/// kept (a live time first, then dispatch, operator, timetable); it remembers
/// the others in [Departure.copyRefs].
///
/// Which copies are one trip is decided without a time window, since the copies'
/// planned times at a stop drift apart along the route (Muri AG, Egg: 18:29:12
/// against 18:31:24), and never with estimated times:
/// * same line, start and end station and planned start time ([Departure.startTime],
///   only planned, so a delay changes nothing): one trip, exactly;
/// * otherwise same line and run number (TrainNumber; dispatch copies have none);
/// * copies with neither: same line and destination place, other source,
///   planned at most 2 minutes apart.
List<Departure> dropDuplicateTrips(List<Departure> deps) {
  int source(Departure d) {
    final ref = d.journeyRef ?? '';
    if (ref.contains(':plan:')) return 2;
    if (isDispatchCopy(d)) return 0;
    return 1;
  }

  int rank(Departure d) => (d.estimated == null ? 10 : 0) + source(d);
  String place(String d) => normalizeName(d.split(',').first);
  String? startKey(Departure d) =>
      d.startTime == null || d.route == null ? null : '${d.line}|${d.route}|${d.startTime!.toUtc().toIso8601String()}';
  String? runKey(Departure d) => d.trainNumber == null ? null : '${d.line}|${d.trainNumber}';

  final trips = <List<Departure>>[];
  final byStart = <String, List<Departure>>{};
  final byRun = <String, List<Departure>>{};
  bool free(List<Departure> trip, Departure d) => !trip.any((o) => source(o) == source(d));
  for (final d in deps) {
    final sk = startKey(d), rk = runKey(d);
    var trip = sk == null ? null : byStart[sk];
    if (trip == null || !free(trip, d)) trip = rk == null ? null : byRun[rk];
    if (trip == null || !free(trip, d)) {
      trip = trips.where((t) {
        final h = t.first;
        // The time rule only where the exact keys cannot decide.
        if (startKey(h) != null && sk != null) return false;
        if (runKey(h) != null && rk != null) return false;
        return h.line == d.line &&
            place(h.destination) == place(d.destination) &&
            free(t, d) &&
            h.planned.difference(d.planned).inSeconds.abs() <= 120;
      }).firstOrNull;
    }
    final joined = trip ?? [];
    if (trip == null) trips.add(joined);
    joined.add(d);
    if (sk != null) byStart.putIfAbsent(sk, () => joined);
    if (rk != null) byRun.putIfAbsent(rk, () => joined);
  }

  // Best copy first; keep the board's order.
  final heads = <Departure, List<Departure>>{};
  for (final t in trips) {
    t.sort((a, b) => rank(a).compareTo(rank(b)));
    heads[t.first] = t;
  }
  return [
    for (final d in deps)
      if (heads[d] case final t?)
        t.length == 1 ? d : d.withExtrasFrom(t.skip(1)).withCopies([for (final o in t.skip(1)) ?o.journeyRef]),
  ];
}

/// A copy's journey carries no live times: gives the stops from where [d]
/// departs on its delay, where the copy has no prediction of its own.
TripDetails withDelay(TripDetails trip, Departure d) {
  final est = d.estimated;
  if (est == null) return trip;
  final delay = est.difference(d.planned);
  final from = d.planned.subtract(const Duration(minutes: 2));
  DateTime? shift(DateTime? t) => t?.add(delay);
  return TripDetails(
    source: trip.source,
    situations: trip.situations,
    continuesAs: trip.continuesAs,
    calls: [
      for (final c in trip.calls)
        c.estimated != null || c.planned == null || c.planned!.isBefore(from)
            ? c
            : TripCall(
                stop: c.stop,
                plannedArrival: c.plannedArrival,
                plannedDeparture: c.plannedDeparture,
                estimatedArrival: shift(c.plannedArrival),
                estimatedDeparture: shift(c.plannedDeparture),
                quay: c.quay,
                cancelled: c.cancelled,
              ),
    ],
  );
}

DepartureBoard boardWithSituations(Stop stop, List<Departure> deps, Iterable<Situation> all) {
  final counts = <String, int>{};
  // Only live departures carry alerts; timetable ones appended later must not dilute the share.
  final live = deps.where((d) => d.realtime).length;
  for (final d in deps) {
    for (final s in d.situations) {
      counts[s.id] = (counts[s.id] ?? 0) + 1;
    }
  }
  bool stopWide(Situation s) => (counts[s.id] ?? 0) == 0 || (live > 2 && counts[s.id]! * 2 >= live);
  final top = all.where(stopWide).toList();
  final topIds = {for (final s in top) s.id};
  return DepartureBoard(
    stop: stop,
    departures: [
      for (final d in deps)
        d.situations.any((s) => topIds.contains(s.id))
            ? d.withSituations(d.situations.where((s) => !topIds.contains(s.id)).toList())
            : d,
    ],
    source: DataSource.live,
    situations: top,
  );
}
