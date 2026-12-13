import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wemlin/data/ojp_client.dart';
import 'package:wemlin/models.dart';
import 'package:xml/xml.dart';
import 'package:wemlin/ui/widgets.dart';

void main() {
  final colors = LineColors.fromJson(
    jsonDecode(File('assets/line_colors.json').readAsStringSync()) as Map<String, Object?>,
  );

  test('Zürich trams have the VBZ colours, by OJP operator id or timetable agency name', () {
    expect(colors.of('4', '849')!.$1, const Color(0xFF4C3C90)); // purple
    expect(colors.of('13', 'Verkehrsbetriebe Zürich')!.$1, const Color(0xFFFFD500)); // yellow
    expect(colors.of('13', 'Verkehrsbetriebe Zürich')!.$2, const Color(0xFF000000)); // black text
    expect(colors.of('2', '849')!.$1, const Color(0xFFE30613)); // red
  });

  test('S-Bahn colours depend on the region of the stop', () {
    const zurich = Stop(ref: 'ch:1:sloid:3000', name: 'Zürich HB', lat: 47.378, lon: 8.540);
    const basel = Stop(ref: 'ch:1:sloid:5000', name: 'Basel SBB', lat: 47.547, lon: 7.590);
    const lausanne = Stop(ref: 'ch:1:sloid:1', name: 'Lausanne', lat: 46.517, lon: 6.629);
    expect(colors.of('S3', '11', at: zurich)!.$1, const Color(0xFF0097D8)); // ZVV map
    expect(colors.of('S3', '11', at: basel)!.$1, const Color(0xFF3F6CB3)); // Basel S-Bahn
    expect(colors.of('S3', '11', at: lausanne), isNull); // neither: neutral badge
    expect(colors.of('S3', '11'), isNull); // no stop known
    expect(colors.of('S10', 'Sihltal-Zürich-Uetliberg-Bahn', at: zurich)!.$1, const Color(0xFFFFCB4E));
  });

  test('Stadtbus Winterthur from the ZVV map', () {
    expect(colors.of('2', '882')!.$1, const Color(0xFFE7000E));
    expect(colors.of('4', 'Stadtbus Winterthur')!.$2, const Color(0xFF000000)); // yellow, black text
  });

  test('every PostAuto line is yellow, live (id) and offline (name)', () {
    for (final (line, op) in [('217', '801'), ('1', '801'), ('12', 'PostAuto AG'), ('342', '765')]) {
      expect(colors.of(line, op), (const Color(0xFFFFCC00), const Color(0xFF000000), null), reason: '$line $op');
    }
  });

  test('no colours for unknown operators or lines', () {
    expect(colors.of('4', null), isNull);
    expect(colors.of('4', 'Somebody Else'), isNull);
    expect(colors.of('999', '849'), isNull);
  });

  test('live departures carry the operator', () {
    final r = parseStopEvents(XmlDocument.parse(File('test/fixtures/ojp_stauffacher.xml').readAsStringSync()));
    expect(r.departures.map((d) => d.operator).toSet(), {'849'});
  });
}
