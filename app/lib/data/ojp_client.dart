/// Minimal client for the OJP 2.0 API of opentransportdata.swiss.
///
/// Docs: https://opentransportdata.swiss/en/cookbook/open-journey-planner-ojp-landing-page/
/// Free plan: 50 requests per minute, 20 000 per day, per API key.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

import '../models.dart';
import '../l10n/l10n.dart';

class OjpException implements Exception {
  OjpException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get unauthorized => statusCode == 401 || statusCode == 403;

  @override
  String toString() => message;
}

class OjpClient {
  OjpClient({
    required this.token,
    http.Client? httpClient,
    this.endpoint = 'https://api.opentransportdata.swiss/ojp20',
    this.requestorRef = 'Takto_prod',
    this.languageOverride,
    this.timeout = const Duration(seconds: 10),
  }) : _http = httpClient ?? http.Client();

  final String token;
  final String endpoint;
  final String requestorRef;

  /// Language of service alerts and names; by default the app's current language.
  final String? languageOverride;
  String get language => languageOverride ?? t.localeName;
  final Duration timeout;
  final http.Client _http;
  int _messageCounter = 0;

  // ---------------------------------------------------------------- requests

  /// Stops whose name matches [query].
  Future<List<Stop>> searchStops(String query, {int limit = 10}) async {
    final doc = await _post('OJPLocationInformationRequest', '''
<InitialInput><Name>${_esc(query)}</Name></InitialInput>
<Restrictions><Type>stop</Type><NumberOfResults>$limit</NumberOfResults></Restrictions>''');
    return parseLocations(doc);
  }

  /// Stops within [radius] metres of a position.
  Future<List<Stop>> nearbyStops(double lat, double lon, {int radius = 500, int limit = 20}) async {
    final doc = await _post('OJPLocationInformationRequest', '''
<InitialInput>
  <GeoRestriction><Circle>
    <Center><siri:Longitude>$lon</siri:Longitude><siri:Latitude>$lat</siri:Latitude></Center>
    <Radius>$radius</Radius>
  </Circle></GeoRestriction>
</InitialInput>
<Restrictions><Type>stop</Type><NumberOfResults>$limit</NumberOfResults></Restrictions>''');
    return parseLocations(doc);
  }

  /// Next departures at [stopRef] from [from], with real-time data; with [arrivals], what arrives there.
  ///
  /// [withStart] adds the previous stops to the request, to learn each trip's
  /// planned start ([Departure.startTime]); the answer is several times larger.
  Future<StopEventResult> departures(
    String stopRef, {
    DateTime? from,
    int limit = 40,
    bool withStart = false,
    bool arrivals = false,
  }) async {
    final when = (from ?? DateTime.now()).toUtc().toIso8601String();
    final doc = await _post('OJPStopEventRequest', '''
<Location>
  <PlaceRef><StopPlaceRef>${_esc(stopRef)}</StopPlaceRef></PlaceRef>
  <DepArrTime>$when</DepArrTime>
</Location>
<Params>
  <NumberOfResults>$limit</NumberOfResults>
  <StopEventType>${arrivals ? 'arrival' : 'departure'}</StopEventType>
  <IncludePreviousCalls>$withStart</IncludePreviousCalls>
  <IncludeOnwardCalls>false</IncludeOnwardCalls>
  <UseRealtimeData>explanatory</UseRealtimeData>
</Params>''');
    return parseStopEvents(doc, withStart: withStart, arrivals: arrivals);
  }

  /// The journey [journeyRef] as seen from [stopRef] around [planned]: its
  /// previous, own and onward stops from a departures request ([arrival]: an arrivals
  /// request, as a trip that ends there has no departure). For trips the
  /// journey request knows no stops of (PostAuto's dispatch copies, "itcs-dispo").
  Future<TripDetails> tripAtStop(String stopRef, String journeyRef, DateTime planned, {bool arrival = false}) async {
    final when = planned.subtract(const Duration(minutes: 1)).toUtc().toIso8601String();
    final doc = await _post('OJPStopEventRequest', '''
<Location>
  <PlaceRef><StopPlaceRef>${_esc(stopRef)}</StopPlaceRef></PlaceRef>
  <DepArrTime>$when</DepArrTime>
</Location>
<Params>
  <NumberOfResults>12</NumberOfResults>
  <StopEventType>${arrival ? 'arrival' : 'departure'}</StopEventType>
  <IncludePreviousCalls>true</IncludePreviousCalls>
  <IncludeOnwardCalls>true</IncludeOnwardCalls>
  <UseRealtimeData>explanatory</UseRealtimeData>
</Params>''');
    return parseTripAtStop(doc, journeyRef);
  }

  /// All stops of a journey, with real-time data.
  Future<TripDetails> tripInfo(String journeyRef, String operatingDay) async {
    final doc = await _post('OJPTripInfoRequest', '''
<JourneyRef>${_esc(journeyRef)}</JourneyRef>
<OperatingDayRef>${_esc(operatingDay)}</OperatingDayRef>
<Params>
  <UseRealtimeData>explanatory</UseRealtimeData>
  <IncludeCalls>true</IncludeCalls>
  <IncludeService>true</IncludeService>
</Params>''');
    return parseTripInfo(doc);
  }

  void close() => _http.close();

  // ---------------------------------------------------------------- transport

  Future<XmlDocument> _post(String requestName, String body) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final id = '${requestName.substring(3, 6)}-${++_messageCounter}';
    final xml =
        '''<?xml version="1.0" encoding="UTF-8"?>
<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
<OJPRequest><siri:ServiceRequest>
<siri:ServiceRequestContext><siri:Language>$language</siri:Language></siri:ServiceRequestContext>
<siri:RequestTimestamp>$now</siri:RequestTimestamp>
<siri:RequestorRef>$requestorRef</siri:RequestorRef>
<$requestName>
<siri:RequestTimestamp>$now</siri:RequestTimestamp>
<siri:MessageIdentifier>$id</siri:MessageIdentifier>
$body
</$requestName>
</siri:ServiceRequest></OJPRequest>
</OJP>''';
    final http.Response res;
    try {
      res = await _http
          .post(
            Uri.parse(endpoint),
            headers: {
              // Through the proxy, which adds the key itself, there is none.
              if (token.isNotEmpty) 'Authorization': 'Bearer $token',
              // In a browser, text/plain spares the CORS check before each new request (about 0.3 s);
              // the proxy reads the body either way.
              'Content-Type': kIsWeb ? 'text/plain; charset=utf-8' : 'application/xml; charset=utf-8',
              // Browsers set their own; asking for it would fail the proxy's CORS check in some.
              if (!kIsWeb) 'User-Agent': 'Takto/1.0',
            },
            body: xml,
          )
          .timeout(timeout);
    } on TimeoutException {
      throw OjpException(t.errTimeout);
    } catch (e) {
      throw OjpException(t.errNoConnection('$e'));
    }
    if (res.statusCode == 429) {
      throw OjpException(t.errTooManyRequests, statusCode: 429);
    }
    if (res.statusCode != 200) {
      throw OjpException(t.errServer(res.statusCode), statusCode: res.statusCode);
    }
    try {
      // The server sends "application/xml" without a charset, which package:http
      // would read as Latin-1. XML defaults to UTF-8, and OJP sends UTF-8.
      return XmlDocument.parse(utf8.decode(res.bodyBytes, allowMalformed: true));
    } on XmlException catch (e) {
      throw OjpException(t.errUnreadable(e.message));
    }
  }
}

String _esc(String s) =>
    s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

// ---------------------------------------------------------------- parsing
// Public so they can be tested against recorded responses.

class StopEventResult {
  const StopEventResult(this.departures, this.situations);

  final List<Departure> departures;

  /// All situations in the response, by situation number.
  final Map<String, Situation> situations;
}

extension _Xml on XmlElement {
  XmlElement? el(String path) {
    XmlElement? cur = this;
    for (final part in path.split('/')) {
      cur = cur?.getElement(part, namespaceUri: '*');
      if (cur == null) return null;
    }
    return cur;
  }

  Iterable<XmlElement> all(String name) => findElements(name, namespaceUri: '*');

  String? txt(String path) {
    final e = el(path);
    if (e == null) return null;
    final t = e.innerText.trim();
    return t.isEmpty ? null : t;
  }

  /// OJP wraps most texts in an inner `<Text>` element.
  String? label(String path) => txt('$path/Text') ?? txt(path);
}

DateTime? _time(String? s) => s == null ? null : DateTime.tryParse(s)?.toLocal();

XmlElement? _delivery(XmlDocument doc, String name) => doc.findAllElements(name, namespaceUri: '*').firstOrNull;

List<Stop> parseLocations(XmlDocument doc) {
  final delivery = _delivery(doc, 'OJPLocationInformationDelivery');
  if (delivery == null) return const [];
  final out = <Stop>[];
  for (final r in delivery.all('PlaceResult')) {
    final place = r.el('Place');
    final sp = place?.el('StopPlace');
    final ref = sp?.txt('StopPlaceRef');
    if (place == null || ref == null) continue;
    out.add(
      Stop(
        ref: ref,
        name: sp!.label('StopPlaceName') ?? place.label('Name') ?? ref,
        lat: double.tryParse(place.txt('GeoPosition/Latitude') ?? ''),
        lon: double.tryParse(place.txt('GeoPosition/Longitude') ?? ''),
      ),
    );
  }
  return out;
}

Map<String, Situation> _parseSituations(XmlElement? context) {
  final out = <String, Situation>{};
  final sits = context?.el('Situations');
  if (sits == null) return out;
  for (final s in sits.all('PtSituation')) {
    final id = s.txt('SituationNumber');
    if (id == null) continue;
    // Texts live in PublishingActions/PublishingAction/PassengerInformationAction/TextualContent.
    final textual = s.findAllElements('TextualContent', namespaceUri: '*').firstOrNull;
    final summary = textual?.txt('SummaryContent/SummaryText') ?? s.txt('Summary');
    if (summary == null) continue;
    final reason = textual?.txt('ReasonContent/ReasonText');
    final description = textual?.txt('DescriptionContent/DescriptionText');
    final duration = textual?.txt('DurationContent/DurationText');
    final detail = [reason, description, duration].whereType<String>().join('\n');
    final priority = int.tryParse(s.txt('Priority') ?? '') ?? 3;
    out[id] = Situation(id: id, summary: summary, detail: detail.isEmpty ? null : detail, severe: priority <= 2);
  }
  return out;
}

List<Situation> _serviceSituations(XmlElement? service, Map<String, Situation> all) {
  final refs = service?.el('SituationFullRefs');
  if (refs == null) return const [];
  return [for (final r in refs.all('SituationFullRef')) ?all[r.txt('SituationNumber')]];
}

TransportMode modeOf(String? ptMode, {String? submode, String? category}) {
  switch (ptMode) {
    case 'rail':
      final c = category?.toUpperCase();
      if (c == 'S' || c == 'SN' || (submode?.contains('suburban') ?? false)) return TransportMode.suburban;
      return TransportMode.train;
    case 'urbanRail':
    case 'metro':
    case 'underground':
      return TransportMode.metro;
    case 'tram':
      return TransportMode.tram;
    case 'bus':
    case 'coach':
    case 'trolleyBus':
      return TransportMode.bus;
    case 'water':
    case 'ferry':
      return TransportMode.ship;
    case 'telecabin':
    case 'cableway':
    case 'funicular':
    case 'lift':
      return TransportMode.cableway;
  }
  return TransportMode.other;
}

Departure _parseService(
  XmlElement service,
  XmlElement call,
  Map<String, Situation> sits, {
  DateTime? startTime,
  bool arrival = false,
}) {
  final category = service.txt('ProductCategory/ShortName/Text') ?? service.txt('ProductCategory/ShortName');
  final mode = service.el('Mode');
  final submode = mode?.children.whereType<XmlElement>().where((e) => e.localName.endsWith('Submode')).firstOrNull;
  final line =
      service.label('PublishedServiceName') ??
      service.label('PublishedLineName') ??
      service.txt('PublicCode') ??
      category ??
      '?';
  final (dep, arr) = (call.el('ServiceDeparture'), call.el('ServiceArrival'));
  final event = arrival ? arr ?? dep : dep ?? arr;
  final planned = _time(event?.txt('TimetabledTime')) ?? DateTime.now();
  return Departure(
    line: line,
    category: category,
    mode: modeOf(mode?.txt('PtMode'), submode: submode?.innerText, category: category),
    destination: service.label('DestinationText') ?? '',
    planned: planned,
    estimated: _time(event?.txt('EstimatedTime')),
    plannedQuay: call.label('PlannedQuay'),
    estimatedQuay: call.label('EstimatedQuay'),
    cancelled: service.txt('Cancelled') == 'true' || call.txt('NotServicedStop') == 'true',
    realtime: true,
    journeyRef: service.txt('JourneyRef'),
    operatingDay: service.txt('OperatingDayRef'),
    situations: _serviceSituations(service, sits),
    operator: service.txt('OperatorRef')?.replaceFirst('ojp:', ''),
    trainNumber: (service.txt('TrainNumber') ?? '').isEmpty ? null : service.txt('TrainNumber'),
    route: switch ((service.txt('OriginStopPointRef'), service.txt('DestinationStopPointRef'))) {
      (final String o, final String d) => '${_stationOf(o)}>${_stationOf(d)}',
      _ => null,
    },
    startTime: startTime,
    features: [
      for (final a in service.all('Attribute'))
        if ((a.txt('Code'), a.label('UserText')) case (final String code, final String text))
          // Notes for one stop (exit side, "ojp…InfoCall…") are no feature of the vehicle.
          if (!code.contains('InfoCall')) TrainFeature(code, text),
    ],
    // OJP gives the occupancy on leaving the stop, which says nothing about who arrives.
    occupancyFirst: arrival ? null : _occupancy(call, 'firstClass'),
    occupancySecond: arrival ? null : _occupancy(call, 'secondClass'),
    origin: service.label('OriginText'),
    arrival: arrival,
  );
}

/// Expected occupancy on leaving [call] in [fareClass]; OJP pads the class with spaces.
Occupancy? _occupancy(XmlElement call, String fareClass) {
  for (final o in call.all('ExpectedDepartureOccupancy')) {
    if (o.txt('FareClass') == fareClass) return Occupancy.fromSiri(o.txt('OccupancyLevel') ?? '');
  }
  return null;
}

/// [withStart]: the answer includes previous calls, so each trip's planned start is known.
StopEventResult parseStopEvents(XmlDocument doc, {bool withStart = false, bool arrivals = false}) {
  final delivery = _delivery(doc, 'OJPStopEventDelivery');
  if (delivery == null) return const StopEventResult([], {});
  final sits = _parseSituations(delivery.el('StopEventResponseContext'));
  final out = <Departure>[];
  for (final r in delivery.all('StopEventResult')) {
    final ev = r.el('StopEvent');
    final call = ev?.el('ThisCall/CallAtStop');
    final service = ev?.el('Service');
    if (call == null || service == null) continue;
    DateTime? start;
    if (withStart) {
      // The planned (never the estimated) departure at the first stop; at the first stop itself, this one.
      final first = ev!.children.whereType<XmlElement>().where((e) => e.localName == 'PreviousCall').firstOrNull;
      start = _time((first?.el('CallAtStop') ?? call).txt('ServiceDeparture/TimetabledTime'));
    }
    out.add(_parseService(service, call, sits, startTime: start, arrival: arrivals));
  }
  out.sort((a, b) => a.effective.compareTo(b.effective));
  return StopEventResult(out, sits);
}

TripDetails parseTripInfo(XmlDocument doc) {
  final delivery = _delivery(doc, 'OJPTripInfoDelivery');
  final result = delivery?.el('TripInfoResult');
  if (delivery == null || result == null) {
    return const TripDetails(calls: [], source: DataSource.live);
  }
  final sits = _parseSituations(delivery.el('TripInfoResponseContext'));
  final places = <String, Stop>{};
  final ctxPlaces = delivery.el('TripInfoResponseContext/Places');
  for (final p in ctxPlaces?.all('Place') ?? const <XmlElement>[]) {
    final ref = p.txt('StopPoint/StopPointRef') ?? p.txt('StopPlace/StopPlaceRef');
    if (ref == null) continue;
    places[ref] = Stop(
      ref: ref,
      name: p.label('Name') ?? ref,
      lat: double.tryParse(p.txt('GeoPosition/Latitude') ?? ''),
      lon: double.tryParse(p.txt('GeoPosition/Longitude') ?? ''),
    );
  }
  final calls = [
    for (final c in result.children.whereType<XmlElement>())
      if (c.localName == 'PreviousCall' || c.localName == 'OnwardCall') c,
  ];
  return TripDetails(
    calls: _orderedCalls(calls, places),
    source: DataSource.live,
    situations: _serviceSituations(result.el('Service'), sits),
    continuesAs: [
      for (final e in result.el('TripInfoResultExtension')?.all('ContinuesAs') ?? const <XmlElement>[])
        ?_continuesAs(e),
    ],
  );
}

Departure? _continuesAs(XmlElement e) {
  final (service, call) = (e.el('Service'), e.el('CallAtStop'));
  return service == null || call == null ? null : _parseService(service, call, const {});
}

/// The journey [journeyRef] from a departures answer that includes previous
/// and onward calls; no stops when it is not among the departures.
TripDetails parseTripAtStop(XmlDocument doc, String journeyRef) {
  final delivery = _delivery(doc, 'OJPStopEventDelivery');
  for (final r in delivery?.all('StopEventResult') ?? const <XmlElement>[]) {
    final ev = r.el('StopEvent');
    final service = ev?.el('Service');
    if (ev == null || service?.txt('JourneyRef') != journeyRef) continue;
    final calls = [
      for (final c in ev.children.whereType<XmlElement>())
        if (c.localName == 'PreviousCall' || c.localName == 'ThisCall' || c.localName == 'OnwardCall')
          ?c.el('CallAtStop'),
    ];
    return TripDetails(
      calls: _orderedCalls(calls, const {}),
      source: DataSource.live,
      situations: _serviceSituations(service, _parseSituations(delivery!.el('StopEventResponseContext'))),
    );
  }
  return const TripDetails(calls: [], source: DataSource.live);
}

/// Stops of a journey from OJP call elements, in the order of the journey.
List<TripCall> _orderedCalls(List<XmlElement> elements, Map<String, Stop> places) {
  final calls = <(int, TripCall)>[];
  for (final c in elements) {
    final ref = c.txt('StopPointRef') ?? '';
    final known = places[ref];
    final name = c.label('StopPointName') ?? known?.name ?? ref;
    calls.add((
      int.tryParse(c.txt('Order') ?? '') ?? calls.length,
      TripCall(
        stop: Stop(ref: _stationOf(ref), name: name, lat: known?.lat, lon: known?.lon),
        plannedArrival: _time(c.txt('ServiceArrival/TimetabledTime')),
        estimatedArrival: _time(c.txt('ServiceArrival/EstimatedTime')),
        plannedDeparture: _time(c.txt('ServiceDeparture/TimetabledTime')),
        estimatedDeparture: _time(c.txt('ServiceDeparture/EstimatedTime')),
        quay: c.label('EstimatedQuay') ?? c.label('PlannedQuay'),
        cancelled: c.txt('NotServicedStop') == 'true',
      ),
    ));
  }
  calls.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final c in calls) c.$2];
}

/// Quay SLOID `ch:1:sloid:3000:10:18` -> station SLOID `ch:1:sloid:3000`.
String _stationOf(String ref) {
  final m = RegExp(r'^(ch:1:sloid:\d+)').firstMatch(ref);
  return m?.group(1) ?? ref;
}
