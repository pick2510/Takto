import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wemlin/data/ojp_client.dart';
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
