// A train's formation (its coaches at each stop), from Takto's own server through the proxy:
// GET <proxy>/formation?journey=…&day=YYYY-MM-DD. OJP has none, so without the proxy there is none.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

enum CoachType { coach, family, couchette, sleeper, restaurant, locomotive, baggage, parked, unknown }

/// What a coach has room for, as the server names it.
enum CoachOffer { wheelchair, business, family, stroller, lowFloor, bicycle, bicycleReservation }

class Coach {
  const Coach({
    required this.position,
    required this.type,
    this.sector,
    this.number,
    this.classes = const [],
    this.offers = const {},
    this.closed = false,
    this.noPassageAhead = false,
    this.noPassageBehind = false,
  });

  /// 1 is the front of the train, in the direction it leaves in.
  final int position;
  final CoachType type;

  /// Platform sector ("A"), where the platform has sectors.
  final String? sector;

  /// The number on the coach ("11"), for reservations.
  final String? number;
  final List<int> classes;
  final Set<CoachOffer> offers;
  final bool closed;

  /// No way through to the next coach towards the front (or the back): the ends of a unit.
  final bool noPassageAhead;
  final bool noPassageBehind;

  bool get firstClass => classes.contains(1);

  factory Coach.fromJson(Map<String, Object?> j) => Coach(
    position: (j['position'] as num?)?.toInt() ?? 0,
    type: CoachType.values.asNameMap()[j['type']] ?? CoachType.unknown,
    sector: j['sector'] as String?,
    number: j['number'] as String?,
    classes: [for (final c in (j['classes'] as List?) ?? const []) (c as num).toInt()],
    offers: {for (final o in (j['offers'] as List?) ?? const []) ?CoachOffer.values.asNameMap()[o]},
    closed: j['closed'] == true,
    noPassageAhead: j['noPassageAhead'] == true,
    noPassageBehind: j['noPassageBehind'] == true,
  );
}

/// Where the coaches [from] to [to] (positions) go, when a train splits on the way.
typedef CoachDestination = ({String name, int from, int to});

class FormationStop {
  const FormationStop({
    required this.stopRef,
    required this.name,
    this.platform,
    this.coaches = const [],
    this.destinations = const [],
  });

  final String stopRef;
  final String name;
  final String? platform;

  /// Front of the train first.
  final List<Coach> coaches;
  final List<CoachDestination> destinations;

  factory FormationStop.fromJson(Map<String, Object?> j) => FormationStop(
    stopRef: j['stop'] as String? ?? '',
    name: j['name'] as String? ?? '',
    platform: j['platform'] as String?,
    coaches: [for (final c in (j['coaches'] as List?) ?? const []) Coach.fromJson((c as Map).cast<String, Object?>())]
      ..sort((a, b) => a.position.compareTo(b.position)),
    destinations: [
      for (final d in (j['destinations'] as List?) ?? const [])
        if (d is Map && d['name'] is String)
          (name: d['name'] as String, from: (d['from'] as num?)?.toInt() ?? 0, to: (d['to'] as num?)?.toInt() ?? 0),
    ],
  );
}

enum FormationStatus { available, pending, none, unsupported, unknown }

class Formation {
  const Formation({required this.status, this.availableFrom, this.stops = const []});

  /// Pending: the operator publishes it later, from [availableFrom] (about 3 h before the train starts).
  final FormationStatus status;
  final DateTime? availableFrom;
  final List<FormationStop> stops;

  static const none = Formation(status: FormationStatus.none);

  factory Formation.fromJson(Map<String, Object?> j) => Formation(
    status: FormationStatus.values.asNameMap()[j['status']] ?? FormationStatus.unknown,
    availableFrom: DateTime.tryParse(j['availableFrom'] as String? ?? '')?.toLocal(),
    stops: [
      for (final s in (j['stops'] as List?) ?? const []) FormationStop.fromJson((s as Map).cast<String, Object?>()),
    ],
  );

  /// The formation at [stopRef], else at the first stop that has coaches.
  FormationStop? at(String? stopRef) {
    final withCoaches = stops.where((s) => s.coaches.isNotEmpty);
    return withCoaches.where((s) => s.stopRef == stopRef).firstOrNull ?? withCoaches.firstOrNull;
  }
}

class FormationClient {
  FormationClient({required this.proxy, http.Client? httpClient}) : _http = httpClient ?? http.Client();

  /// The proxy's address, as for OJP requests.
  final String proxy;
  final http.Client _http;

  /// [day] is the journey's operating day (YYYY-MM-DD). Failures count as "none": no coach strip.
  Future<Formation> fetch(String journeyRef, String day) async {
    final url = Uri.parse(proxy.endsWith('/') ? proxy : '$proxy/')
        .resolve('formation')
        .replace(queryParameters: {'journey': journeyRef, 'day': day});
    try {
      final res = await _http.get(url).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return Formation.none;
      return Formation.fromJson((jsonDecode(utf8.decode(res.bodyBytes)) as Map).cast<String, Object?>());
    } catch (_) {
      return Formation.none; // also an answer of another shape: no coach strip rather than an error
    }
  }
}
