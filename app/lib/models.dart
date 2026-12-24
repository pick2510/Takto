/// Plain data classes shared by the online (OJP) and offline (pack) sources.
library;

/// A station. [ref] is the id OJP 2.0 understands, e.g. `ch:1:sloid:3000`.
class Stop {
  const Stop({required this.ref, required this.name, this.lat, this.lon, this.distance});

  final String ref;
  final String name;
  final double? lat;
  final double? lon;

  /// Metres from the user, when the stop came from a nearby search.
  final double? distance;

  Stop withDistance(double d) => Stop(ref: ref, name: name, lat: lat, lon: lon, distance: d);

  Map<String, dynamic> toJson() => {'ref': ref, 'name': name, 'lat': lat, 'lon': lon};

  factory Stop.fromJson(Map<String, dynamic> j) => Stop(
    ref: j['ref'] as String,
    name: j['name'] as String,
    lat: (j['lat'] as num?)?.toDouble(),
    lon: (j['lon'] as num?)?.toDouble(),
  );

  @override
  bool operator ==(Object other) => other is Stop && other.ref == ref;

  @override
  int get hashCode => ref.hashCode;
}

/// Kind of vehicle, used for the line badge colour and icon.
enum TransportMode { train, suburban, tram, bus, ship, cableway, metro, other }

/// A line that departs from a stop, as the journey view lists it next to each stop.
class StopLine {
  const StopLine({required this.line, required this.mode, this.operator});

  final String line;
  final TransportMode mode;

  /// GTFS agency id, for the line colours.
  final String? operator;

  /// Trains first, then by mode as a traveller ranks them; within a mode 2 before 14, and 14 before 14E.
  static int compare(StopLine a, StopLine b) {
    final byMode = _modeRank.indexOf(a.mode).compareTo(_modeRank.indexOf(b.mode));
    if (byMode != 0) return byMode;
    final na = int.tryParse(RegExp(r'\d+').firstMatch(a.line)?.group(0) ?? '');
    final nb = int.tryParse(RegExp(r'\d+').firstMatch(b.line)?.group(0) ?? '');
    final prefix = a.line.replaceAll(RegExp(r'\d.*'), '').compareTo(b.line.replaceAll(RegExp(r'\d.*'), ''));
    if (prefix != 0) return prefix;
    if (na != null && nb != null && na != nb) return na.compareTo(nb);
    return a.line.compareTo(b.line);
  }

  static const _modeRank = [
    TransportMode.train,
    TransportMode.suburban,
    TransportMode.metro,
    TransportMode.tram,
    TransportMode.bus,
    TransportMode.ship,
    TransportMode.cableway,
    TransportMode.other,
  ];
}

/// A service alert (SIRI situation).
class Situation {
  const Situation({required this.id, required this.summary, this.detail, this.severe = false});

  final String id;
  final String summary;
  final String? detail;
  final bool severe;
}

/// Data needed to show the stops of the journey offline.
class OfflineTripRef {
  const OfflineTripRef({required this.patternId, required this.tripStart, required this.serviceDay});

  final int patternId;

  /// Seconds after midnight of [serviceDay] at which the trip starts.
  final int tripStart;
  final DateTime serviceDay;
}

class Departure {
  const Departure({
    required this.line,
    required this.mode,
    required this.destination,
    required this.planned,
    this.estimated,
    this.plannedQuay,
    this.estimatedQuay,
    this.cancelled = false,
    this.realtime = false,
    this.journeyRef,
    this.operatingDay,
    this.offlineTrip,
    this.situations = const [],
    this.category,
    this.operator,
    this.copyRefs = const [],
    this.trainNumber,
    this.route,
    this.startTime,
    this.features = const [],
    this.occupancyFirst,
    this.occupancySecond,
    this.origin,
    this.arrival = false,
  });

  /// An arrival at the board's stop: [planned] and [estimated] are when it gets there.
  final bool arrival;

  /// Where the trip starts; what an arrivals board shows instead of [destination].
  final String? origin;

  /// What the vehicle offers (restaurant, family zone, bikes...), as OJP lists it.
  final List<TrainFeature> features;

  /// Expected occupancy from this stop on, per class; null where unknown.
  final Occupancy? occupancyFirst;
  final Occupancy? occupancySecond;

  /// Planned departure at the trip's first stop; only known when the departures
  /// were asked with previous calls. With [route] it identifies a trip exactly,
  /// whatever the delay: all copies of a trip share it.
  final DateTime? startTime;

  /// The run number (OJP TrainNumber, e.g. "21725"): the same for the timetable's
  /// and the operator's copy of a trip; dispatch copies have none.
  final String? trainNumber;

  /// Start and end station of the trip ("ch:1:sloid:73178>ch:1:sloid:72744"),
  /// to match a dispatch copy to its trip.
  final String? route;

  /// Journey ids of other copies of this trip that were merged into this one
  /// (see dropDuplicateTrips), best first. The live dispatch copy has no stop
  /// list, so the journey is loaded from one of these.
  final List<String> copyRefs;

  /// Operator: the OJP / GTFS agency id ("849") for live data, the agency
  /// name ("Verkehrsbetriebe Zürich") from the offline timetable. Picks the
  /// line colours.
  final String? operator;

  /// Published line name: "4", "S12", "IC 5".
  final String line;
  final TransportMode mode;

  /// Category such as "T", "B", "S", "IR" (offline) or the OJP product category.
  final String? category;
  final String destination;
  final DateTime planned;

  /// Real-time prediction; null when only the timetable is known.
  final DateTime? estimated;
  final String? plannedQuay;
  final String? estimatedQuay;
  final bool cancelled;

  /// True when the data came from the live API (even if no prediction exists).
  final bool realtime;
  final String? journeyRef;
  final String? operatingDay;
  final OfflineTripRef? offlineTrip;
  final List<Situation> situations;

  DateTime get effective => estimated ?? planned;

  Departure withSituations(List<Situation> s) => _copy(situations: s);

  Departure withCopies(List<String> refs) => _copy(copyRefs: refs);

  /// Fills in what this copy lacks from another copy of the same trip: not every
  /// source sends the features and occupancy.
  Departure withExtrasFrom(Iterable<Departure> others) {
    if (features.isNotEmpty && (occupancyFirst != null || occupancySecond != null)) return this;
    final f = features.isNotEmpty ? null : others.map((o) => o.features).where((f) => f.isNotEmpty).firstOrNull;
    final o = occupancyFirst != null || occupancySecond != null
        ? null
        : others.where((o) => o.occupancyFirst != null || o.occupancySecond != null).firstOrNull;
    if (f == null && o == null) return this;
    return _copy(features: f, occupancy: o == null ? null : (o.occupancyFirst, o.occupancySecond));
  }

  Departure _copy({
    List<Situation>? situations,
    List<String>? copyRefs,
    List<TrainFeature>? features,
    (Occupancy?, Occupancy?)? occupancy,
  }) => Departure(
    line: line,
    mode: mode,
    destination: destination,
    planned: planned,
    estimated: estimated,
    plannedQuay: plannedQuay,
    estimatedQuay: estimatedQuay,
    cancelled: cancelled,
    realtime: realtime,
    journeyRef: journeyRef,
    operatingDay: operatingDay,
    offlineTrip: offlineTrip,
    situations: situations ?? this.situations,
    category: category,
    operator: operator,
    copyRefs: copyRefs ?? this.copyRefs,
    trainNumber: trainNumber,
    route: route,
    startTime: startTime,
    features: features ?? this.features,
    occupancyFirst: occupancy == null ? occupancyFirst : occupancy.$1,
    occupancySecond: occupancy == null ? occupancySecond : occupancy.$2,
    origin: origin,
    arrival: arrival,
  );

  /// Delay in whole minutes, rounded down; 0 when on time or unknown.
  int get delayMinutes => estimated == null ? 0 : estimated!.difference(planned).inMinutes;

  String? get quay => estimatedQuay ?? plannedQuay;

  /// True when the platform really changed. Narrowing "41/42" to "42" is not a change.
  bool get quayChanged =>
      estimatedQuay != null && plannedQuay != null && !plannedQuay!.split('/').contains(estimatedQuay);
}

/// Expected occupancy, in the three steps passengers are shown.
enum Occupancy {
  low,
  medium,
  high;

  /// From a SIRI occupancy level; null for unknown values.
  static Occupancy? fromSiri(String level) => switch (level.trim()) {
    'empty' || 'manySeatsAvailable' => low,
    'fewSeatsAvailable' => medium,
    'standingRoomOnly' || 'crushedStandingRoomOnly' || 'full' || 'notAcceptingPassengers' => high,
    _ => null,
  };
}

/// A service attribute from OJP: a code such as "A__WR" (restaurant) and its text in the
/// request's language.
class TrainFeature {
  const TrainFeature(this.code, this.text);
  final String code;
  final String text;
}

/// Result of a departures query, with where it came from.
class DepartureBoard {
  const DepartureBoard({
    required this.stop,
    required this.departures,
    required this.source,
    this.situations = const [],
    this.onlineError,
  });

  final Stop stop;
  final List<Departure> departures;
  final DataSource source;

  /// Alerts concerning the whole stop or its lines.
  final List<Situation> situations;

  /// Why live data is missing, when [source] is not [DataSource.live].
  final String? onlineError;
}

enum DataSource { live, offline, none }

/// One stop of a journey.
class TripCall {
  const TripCall({
    required this.stop,
    this.plannedArrival,
    this.plannedDeparture,
    this.estimatedArrival,
    this.estimatedDeparture,
    this.quay,
    this.cancelled = false,
  });

  final Stop stop;
  final DateTime? plannedArrival;
  final DateTime? plannedDeparture;
  final DateTime? estimatedArrival;
  final DateTime? estimatedDeparture;
  final String? quay;
  final bool cancelled;

  DateTime? get planned => plannedDeparture ?? plannedArrival;
  DateTime? get estimated => estimatedDeparture ?? estimatedArrival;
}

class TripDetails {
  const TripDetails({
    required this.calls,
    required this.source,
    this.situations = const [],
    this.continuesAs = const [],
  });

  final List<TripCall> calls;
  final DataSource source;
  final List<Situation> situations;

  /// What the vehicle goes on as from the last stop while passengers stay seated: another line (PostAuto
  /// 217 becomes the 200 in Affoltern), or both halves of a train that is divided. Only Takto's own
  /// server tells.
  final List<Departure> continuesAs;
}
