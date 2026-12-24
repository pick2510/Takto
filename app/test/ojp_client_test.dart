// Parser tests against OJP 2.0 responses shaped like the cookbook examples
// (https://opentransportdata.swiss/cookbook/ojpstopeventrequest-2-0/).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:takto/data/ojp_client.dart';
import 'package:takto/models.dart';
import 'package:xml/xml.dart';

const _stopEvents = '''<?xml version="1.0" encoding="UTF-8"?>
<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
 <OJPResponse><siri:ServiceDelivery>
  <siri:ResponseTimestamp>2026-12-14T07:58:00Z</siri:ResponseTimestamp>
  <OJPStopEventDelivery>
   <StopEventResponseContext>
    <Situations>
     <PtSituation>
      <siri:SituationNumber>ch:1:sstid:100001:sx-1</siri:SituationNumber>
      <siri:Priority>2</siri:Priority>
      <siri:PublishingActions><siri:PublishingAction><siri:PassengerInformationAction>
       <siri:TextualContent>
        <siri:SummaryContent><siri:SummaryText>Line 2: diversion via Paradeplatz</siri:SummaryText></siri:SummaryContent>
        <siri:ReasonContent><siri:ReasonText>Construction work</siri:ReasonText></siri:ReasonContent>
       </siri:TextualContent>
      </siri:PassengerInformationAction></siri:PublishingAction></siri:PublishingActions>
     </PtSituation>
     <PtSituation>
      <siri:SituationNumber>ch:1:sstid:100001:sx-2</siri:SituationNumber>
      <siri:PublishingActions><siri:PublishingAction><siri:PassengerInformationAction>
       <siri:TextualContent><siri:SummaryContent><siri:SummaryText>Lift out of service</siri:SummaryText></siri:SummaryContent></siri:TextualContent>
      </siri:PassengerInformationAction></siri:PublishingAction></siri:PublishingActions>
     </PtSituation>
    </Situations>
   </StopEventResponseContext>
   <StopEventResult>
    <ResultId>2</ResultId>
    <StopEvent>
     <ThisCall><CallAtStop>
      <siri:StopPointRef>ch:1:sloid:91381:0:1</siri:StopPointRef>
      <StopPointName><Text>Zürich, Stauffacher</Text></StopPointName>
      <PlannedQuay><Text>C</Text></PlannedQuay>
      <ServiceDeparture>
       <TimetabledTime>2026-12-14T08:05:00Z</TimetabledTime>
       <EstimatedTime>2026-12-14T08:09:30Z</EstimatedTime>
      </ServiceDeparture>
      <Order>7</Order>
     </CallAtStop></ThisCall>
     <Service>
      <OperatingDayRef>2026-12-14</OperatingDayRef>
      <JourneyRef>ch:1:sjyid:100001:2-abc</JourneyRef>
      <siri:LineRef>ch:1:slnid:2</siri:LineRef>
      <Mode><PtMode>tram</PtMode><siri:TramSubmode>cityTram</siri:TramSubmode></Mode>
      <ProductCategory><ShortName><Text>T</Text></ShortName></ProductCategory>
      <PublishedServiceName><Text>2</Text></PublishedServiceName>
      <DestinationText><Text>Zürich, Tiefenbrunnen</Text></DestinationText>
      <SituationFullRefs><SituationFullRef>
       <siri:ParticipantRef>ski</siri:ParticipantRef>
       <siri:SituationNumber>ch:1:sstid:100001:sx-1</siri:SituationNumber>
      </SituationFullRef></SituationFullRefs>
     </Service>
    </StopEvent>
   </StopEventResult>
   <StopEventResult>
    <ResultId>1</ResultId>
    <StopEvent>
     <ThisCall><CallAtStop>
      <siri:StopPointRef>ch:1:sloid:91381:0:2</siri:StopPointRef>
      <PlannedQuay><Text>4</Text></PlannedQuay>
      <EstimatedQuay><Text>5</Text></EstimatedQuay>
      <ServiceDeparture><TimetabledTime>2026-12-14T08:01:00Z</TimetabledTime></ServiceDeparture>
     </CallAtStop></ThisCall>
     <Service>
      <OperatingDayRef>2026-12-14</OperatingDayRef>
      <JourneyRef>ch:1:sjyid:100001:s12</JourneyRef>
      <Mode><PtMode>rail</PtMode></Mode>
      <ProductCategory><ShortName><Text>S</Text></ShortName></ProductCategory>
      <PublishedServiceName><Text>S12</Text></PublishedServiceName>
      <DestinationText><Text>Brugg AG</Text></DestinationText>
      <Cancelled>true</Cancelled>
     </Service>
    </StopEvent>
   </StopEventResult>
  </OJPStopEventDelivery>
 </siri:ServiceDelivery></OJPResponse>
</OJP>''';

const _tripInfo = '''<?xml version="1.0" encoding="UTF-8"?>
<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
 <OJPResponse><siri:ServiceDelivery><OJPTripInfoDelivery>
  <TripInfoResult>
   <OnwardCall>
    <siri:StopPointRef>ch:1:sloid:91002:0:1</siri:StopPointRef>
    <StopPointName><Text>Zürich, Tiefenbrunnen</Text></StopPointName>
    <ServiceArrival><TimetabledTime>2026-12-14T08:20:00Z</TimetabledTime><EstimatedTime>2026-12-14T08:23:00Z</EstimatedTime></ServiceArrival>
    <Order>3</Order>
   </OnwardCall>
   <PreviousCall>
    <siri:StopPointRef>ch:1:sloid:91381:0:1</siri:StopPointRef>
    <StopPointName><Text>Zürich, Stauffacher</Text></StopPointName>
    <PlannedQuay><Text>C</Text></PlannedQuay>
    <ServiceDeparture><TimetabledTime>2026-12-14T08:05:00Z</TimetabledTime></ServiceDeparture>
    <Order>1</Order>
   </PreviousCall>
   <OnwardCall>
    <siri:StopPointRef>ch:1:sloid:91384:0:1</siri:StopPointRef>
    <StopPointName><Text>Zürich, Paradeplatz</Text></StopPointName>
    <ServiceArrival><TimetabledTime>2026-12-14T08:08:00Z</TimetabledTime></ServiceArrival>
    <ServiceDeparture><TimetabledTime>2026-12-14T08:08:00Z</TimetabledTime></ServiceDeparture>
    <Order>2</Order>
   </OnwardCall>
   <Service><PublishedServiceName><Text>2</Text></PublishedServiceName></Service>
  </TripInfoResult>
 </OJPTripInfoDelivery></siri:ServiceDelivery></OJPResponse>
</OJP>''';

const _locations = '''<?xml version="1.0" encoding="UTF-8"?>
<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
 <OJPResponse><siri:ServiceDelivery><OJPLocationInformationDelivery>
  <PlaceResult>
   <Place>
    <StopPlace><StopPlaceRef>ch:1:sloid:7000</StopPlaceRef><StopPlaceName><Text>Bern</Text></StopPlaceName></StopPlace>
    <Name><Text>Bern (Bern)</Text></Name>
    <GeoPosition><siri:Longitude>7.43913</siri:Longitude><siri:Latitude>46.94883</siri:Latitude></GeoPosition>
    <Mode><PtMode>rail</PtMode></Mode>
   </Place>
   <Complete>true</Complete><Probability>1</Probability>
  </PlaceResult>
 </OJPLocationInformationDelivery></siri:ServiceDelivery></OJPResponse>
</OJP>''';

void main() {
  test('stop events: times, real-time, quays, cancellation, situations', () {
    final r = parseStopEvents(XmlDocument.parse(_stopEvents));
    expect(r.departures.length, 2);

    final s12 = r.departures[0]; // sorted by effective time
    expect(s12.line, 'S12');
    expect(s12.mode, TransportMode.suburban);
    expect(s12.cancelled, isTrue);
    expect(s12.quay, '5');
    expect(s12.quayChanged, isTrue);
    expect(s12.estimated, isNull);

    final tram = r.departures[1];
    expect(tram.line, '2');
    expect(tram.mode, TransportMode.tram);
    expect(tram.destination, 'Zürich, Tiefenbrunnen');
    expect(tram.planned, DateTime.utc(2026, 12, 14, 8, 5).toLocal());
    expect(tram.delayMinutes, 4);
    expect(tram.realtime, isTrue);
    expect(tram.journeyRef, 'ch:1:sjyid:100001:2-abc');
    expect(tram.operatingDay, '2026-12-14');
    expect(tram.situations.single.summary, 'Line 2: diversion via Paradeplatz');
    expect(tram.situations.single.detail, 'Construction work');
    expect(tram.situations.single.severe, isTrue);

    expect(r.situations.length, 2);
  });

  test('trip info: calls sorted by order, station refs, real-time', () {
    final t = parseTripInfo(XmlDocument.parse(_tripInfo));
    expect(t.calls.map((c) => c.stop.name), ['Zürich, Stauffacher', 'Zürich, Paradeplatz', 'Zürich, Tiefenbrunnen']);
    expect(t.calls.first.stop.ref, 'ch:1:sloid:91381');
    expect(t.calls.first.quay, 'C');
    expect(t.calls.last.estimated, DateTime.utc(2026, 12, 14, 8, 23).toLocal());
  });

  test('trip info: the line the vehicle goes on as', () {
    expect(parseTripInfo(XmlDocument.parse(_tripInfo)).continuesAs, isEmpty);
    // As Takto's server sends it, after everything OJP has.
    final t = parseTripInfo(
      XmlDocument.parse(
        _tripInfo.replaceFirst('</TripInfoResult>', '''
<TripInfoResultExtension><ContinuesAs>
<CallAtStop><siri:StopPointRef>ch:1:sloid:91002</siri:StopPointRef>
<ServiceDeparture><TimetabledTime>2026-12-14T08:27:00Z</TimetabledTime><EstimatedTime>2026-12-14T08:29:00Z</EstimatedTime></ServiceDeparture></CallAtStop>
<Service><OperatingDayRef>2026-12-14</OperatingDayRef><JourneyRef>next</JourneyRef><Mode><PtMode>bus</PtMode></Mode>
<PublishedServiceName><Text>31</Text></PublishedServiceName><siri:OperatorRef>ojp:849</siri:OperatorRef>
<DestinationText><Text>Zollikon</Text></DestinationText></Service>
</ContinuesAs></TripInfoResultExtension></TripInfoResult>'''),
      ),
    );
    expect(t.calls, hasLength(3));
    final next = t.continuesAs.single;
    expect((next.line, next.mode, next.destination, next.journeyRef), ('31', TransportMode.bus, 'Zollikon', 'next'));
    expect(next.planned, DateTime.utc(2026, 12, 14, 8, 27).toLocal());
    expect(next.delayMinutes, 2);
  });

  test('location search', () {
    final s = parseLocations(XmlDocument.parse(_locations)).single;
    expect(s.ref, 'ch:1:sloid:7000');
    expect(s.name, 'Bern');
    expect(s.lat, closeTo(46.94883, 1e-6));
  });

  test('request carries bearer token and a valid OJP 2.0 body', () async {
    late http.Request sent;
    final client = OjpClient(
      token: 'secret',
      httpClient: MockClient((req) async {
        sent = req;
        return http.Response(_stopEvents, 200, headers: {'content-type': 'application/xml; charset=utf-8'});
      }),
    );
    final r = await client.departures('ch:1:sloid:91381', from: DateTime.utc(2026, 12, 14, 8));
    expect(r.departures, hasLength(2));
    expect(sent.headers['Authorization'], 'Bearer secret');
    final body = XmlDocument.parse(sent.body);
    expect(body.rootElement.getAttribute('version'), '2.0');
    expect(body.findAllElements('StopPlaceRef').single.innerText, 'ch:1:sloid:91381');
    expect(body.findAllElements('DepArrTime').single.innerText, '2026-12-14T08:00:00.000Z');
    expect(body.findAllElements('UseRealtimeData').single.innerText, 'explanatory');
  });

  test('arrivals: asked as such, with the arrival time and the origin', () async {
    late http.Request sent;
    final client = OjpClient(
      token: 'k',
      httpClient: MockClient((req) async {
        sent = req;
        return http.Response(
          '''<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0">
<OJPResponse><siri:ServiceDelivery><OJPStopEventDelivery><StopEventResult><StopEvent>
 <ThisCall><CallAtStop>
  <ServiceArrival><TimetabledTime>2026-12-14T08:00:00Z</TimetabledTime><EstimatedTime>2026-12-14T08:03:00Z</EstimatedTime></ServiceArrival>
  <ServiceDeparture><TimetabledTime>2026-12-14T08:10:00Z</TimetabledTime></ServiceDeparture>
 </CallAtStop></ThisCall>
 <Service><Mode><PtMode>rail</PtMode></Mode><PublishedServiceName><Text>IC5</Text></PublishedServiceName>
  <OriginText><Text>Lausanne</Text></OriginText><DestinationText><Text>Rorschach</Text></DestinationText></Service>
</StopEvent></StopEventResult></OJPStopEventDelivery></siri:ServiceDelivery></OJPResponse></OJP>''',
          200,
          headers: {'content-type': 'application/xml; charset=utf-8'},
        );
      }),
    );
    final d = (await client.departures('ch:1:sloid:3000', arrivals: true)).departures.single;
    expect(XmlDocument.parse(sent.body).findAllElements('StopEventType').single.innerText, 'arrival');
    expect(d.planned.toUtc(), DateTime.utc(2026, 12, 14, 8));
    expect(d.delayMinutes, 3);
    expect((d.origin, d.destination, d.arrival), ('Lausanne', 'Rorschach', true));
  });

  test('HTTP errors become OjpException', () async {
    final client = OjpClient(token: 'x', httpClient: MockClient((_) async => http.Response('', 401)));
    expect(
      () => client.departures('ch:1:sloid:1'),
      throwsA(isA<OjpException>().having((e) => e.unauthorized, 'unauthorized', isTrue)),
    );
  });

  test('UTF-8 is used even when the server sends no charset', () async {
    final client = OjpClient(
      token: 'k',
      httpClient: MockClient(
        (_) async => http.Response.bytes(utf8.encode(_stopEvents), 200, headers: {'content-type': 'application/xml'}),
      ),
    );
    final r = await client.departures('ch:1:sloid:91381');
    expect(r.departures.last.destination, 'Zürich, Tiefenbrunnen');
  });

  test("a dispatch-only trip: its stops from the departures with previous and onward calls", () {
    // Shortened from the answer at Muri AG, Egg, 13 Dec 2026 (PostAuto 217, itcs-dispo).
    String call(String kind, String name, int order, String planned, String est) =>
        '<$kind><CallAtStop><siri:StopPointRef>ch:1:sloid:$order::1</siri:StopPointRef>'
        '<StopPointName><Text>$name</Text></StopPointName>'
        '<ServiceDeparture><TimetabledTime>$planned</TimetabledTime><EstimatedTime>$est</EstimatedTime></ServiceDeparture>'
        '<Order>$order</Order></CallAtStop></$kind>';
    String event(String ref, String calls) =>
        '<StopEventResult><StopEvent>$calls<Service><JourneyRef>$ref</JourneyRef>'
        '<PublishedServiceName><Text>217</Text></PublishedServiceName></Service></StopEvent></StopEventResult>';
    final doc = XmlDocument.parse(
      '<OJP xmlns="http://www.vdv.de/ojp" xmlns:siri="http://www.siri.org.uk/siri" version="2.0"><OJPResponse>'
      '<siri:ServiceDelivery><OJPStopEventDelivery>'
      '${event('other', call('ThisCall', 'x', 1, '2026-12-13T17:00:00Z', '2026-12-13T17:00:00Z'))}'
      '${event('ch:1:sjyid:100602:itcs-dispo:69d6', call('OnwardCall', 'Muri AG, Kreisel', 18, '2026-12-13T17:13:54Z', '2026-12-13T17:19:12Z') + call('PreviousCall', 'Affoltern a.A., Bahnhof', 1, '2026-12-13T16:54:00Z', '2026-12-13T16:59:18Z') + call('ThisCall', 'Muri AG, Egg', 17, '2026-12-13T17:13:12Z', '2026-12-13T17:18:30Z'))}'
      '</OJPStopEventDelivery></siri:ServiceDelivery></OJPResponse></OJP>',
    );
    final t = parseTripAtStop(doc, 'ch:1:sjyid:100602:itcs-dispo:69d6');
    expect(t.calls.map((c) => c.stop.name), ['Affoltern a.A., Bahnhof', 'Muri AG, Egg', 'Muri AG, Kreisel']);
    expect(t.calls[1].estimated, DateTime.utc(2026, 12, 13, 17, 18, 30).toLocal());
    expect(parseTripAtStop(doc, 'missing').calls, isEmpty);
  });
}
