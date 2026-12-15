import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../models.dart';
import 'adaptive.dart';
import 'train_glyphs.dart';

/// One of the train icons (tool/train_icons.py), in the text colour unless [color] is given.
class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 16, this.color, this.semanticLabel});

  final TrainGlyph glyph;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? IconTheme.of(context).color!;
    final icon = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(glyph, c)),
    );
    return semanticLabel == null ? ExcludeSemantics(child: icon) : Semantics(label: semanticLabel, child: icon);
  }
}

class _GlyphPainter extends CustomPainter implements GlyphInk {
  _GlyphPainter(this.glyph, this.color);

  final TrainGlyph glyph;
  final Color color;
  late Canvas _canvas;

  @override
  void paint(Canvas canvas, Size size) {
    _canvas = canvas;
    // Cut-outs ([clear]) need a layer of their own, so that they only cut the icon, not what lies
    // beneath it. Only for those: in a browser on a phone, a layer for each icon of a board made
    // scrolling jerky.
    if (glyphsWithCutouts.contains(glyph)) {
      canvas.saveLayer(Offset.zero & size, Paint());
    } else {
      canvas.save();
    }
    canvas.scale(size.width / 24);
    paintGlyph(glyph, this);
    canvas.restore();
  }

  Paint _line(double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void stroke(Path path, double width) => _canvas.drawPath(path, _line(width)..color = color);

  @override
  void fill(Path path, double opacity) =>
      _canvas.drawPath(path, Paint()..color = color.withValues(alpha: color.a * opacity));

  @override
  void clear(Path path, double width) => _canvas.drawPath(path, _line(width)..blendMode = BlendMode.clear);

  @override
  void group(double dx, double dy, double scale, void Function() draw) {
    _canvas.save();
    _canvas.translate(dx, dy);
    _canvas.scale(scale);
    draw();
    _canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}

/// The icon for an OJP service attribute; null for attributes without one.
TrainGlyph? glyphFor(String code) => switch (code) {
  'A__WR' => TrainGlyph.restaurant,
  'A__WS' => TrainGlyph.bistro,
  'A__SN' => TrainGlyph.vending,
  'A__FA' => TrainGlyph.playArea,
  'A__FZ' => TrainGlyph.familyZone,
  'A__RZ' => TrainGlyph.quietZone,
  'A__BZ' => TrainGlyph.businessZone,
  'A__NF' => TrainGlyph.stepFree,
  'A__PH' => TrainGlyph.steps,
  'A___R' => TrainGlyph.reservation,
  'A___2' => TrainGlyph.secondClassOnly,
  'A__WV' || 'A__FS' => TrainGlyph.wifi,
  'A__VR' => TrainGlyph.bikeReservation,
  'A__VB' => TrainGlyph.bikeLimited,
  'A__VN' => TrainGlyph.noBike,
  'I_1lM' => TrainGlyph.plane,
  _ => null,
};

/// The feature's text: OJP's own, or for the offline timetable, which has codes only, the official
/// attribute text in the app's language.
String featureLabel(TrainFeature f) {
  if (f.text.isNotEmpty) return f.text;
  return switch (f.code) {
    'A__WR' => t.featureRestaurant,
    'A__WS' => t.featureBistro,
    'A__SN' => t.featureCatering,
    'A__FA' => t.featureFamilyCoach,
    'A__FZ' => t.featureFamilyZone,
    'A__RZ' => t.featureQuietZone,
    'A__BZ' => t.featureBusinessZone,
    'A__NF' => t.featureLowFloor,
    'A__PH' => t.featureStep,
    'A___R' => t.featureSeatReservation,
    'A___2' => t.featureSecondClassOnly,
    'A__WV' => t.featureWifi,
    'A__FS' => t.featureFreeSurf,
    'A__VR' => t.featureBikeReservation,
    'A__VB' => t.featureBikeLimited,
    'A__VN' => t.featureNoBike,
    _ => f.code,
  };
}

/// Board rows show only what sets a vehicle apart, at most one per group: step-free access, Wi-Fi
/// and reservations are on nearly every train and would only fill the row.
const _boardGroups = [
  [TrainGlyph.restaurant, TrainGlyph.bistro, TrainGlyph.vending],
  [TrainGlyph.playArea, TrainGlyph.familyZone],
  [TrainGlyph.quietZone],
  [TrainGlyph.businessZone],
  [TrainGlyph.noBike, TrainGlyph.bikeReservation, TrainGlyph.bikeLimited],
  [TrainGlyph.secondClassOnly],
];

/// The features a board row shows, with their texts, at most [max].
List<(TrainGlyph, String)> boardFeatures(List<TrainFeature> features, {int max = 4}) {
  final have = {for (final f in features) ?glyphFor(f.code): featureLabel(f)};
  return [
    for (final group in _boardGroups)
      if (group.where(have.containsKey).firstOrNull case final g?) (g, have[g]!),
  ].take(max).toList();
}

TrainGlyph occupancyGlyph(Occupancy o) => switch (o) {
  Occupancy.low => TrainGlyph.occupancyLow,
  Occupancy.medium => TrainGlyph.occupancyMedium,
  Occupancy.high => TrainGlyph.occupancyHigh,
};

String occupancyText(Occupancy o) => switch (o) {
  Occupancy.low => t.occupancyLow,
  Occupancy.medium => t.occupancyMedium,
  Occupancy.high => t.occupancyHigh,
};

/// For a board row: "1 [figures]  2 [figures]", then the distinctive features; empty if none.
List<InlineSpan> featureSpans(Departure d, {double size = 17}) {
  Widget gap(double w) => SizedBox(width: w);
  final spans = <InlineSpan>[];
  for (final (label, cls, o) in [('1', t.firstClass, d.occupancyFirst), ('2', t.secondClass, d.occupancySecond)]) {
    if (o == null) continue;
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Semantics(
          label: '$cls: ${occupancyText(o)}',
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label),
                gap(1),
                GlyphIcon(occupancyGlyph(o), size: size),
                gap(6),
              ],
            ),
          ),
        ),
      ),
    );
  }
  for (final (g, text) in boardFeatures(d.features)) {
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.only(right: 4),
          child: GlyphIcon(g, size: size, semanticLabel: text),
        ),
      ),
    );
  }
  return spans;
}

/// The journey view's "On board" card: expected occupancy and every feature, with its text.
class OnBoardCard extends StatelessWidget {
  const OnBoardCard({super.key, required this.departure});

  final Departure departure;

  static bool hasContent(Departure d) => d.features.isNotEmpty || d.occupancyFirst != null || d.occupancySecond != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final d = departure;
    Widget row(Widget icon, String text, {String? label}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(width: 22, child: Center(child: icon)),
          const SizedBox(width: 12),
          if (label != null) Text('$label  ', style: const TextStyle(fontWeight: FontWeight.w600)),
          Expanded(child: Text(text)),
        ],
      ),
    );
    final seen = <String>{};
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: DefaultTextStyle.merge(
            style: theme.textTheme.bodyMedium,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(t.onBoard, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 6),
                for (final (cls, o) in [(t.firstClass, d.occupancyFirst), (t.secondClass, d.occupancySecond)])
                  if (o != null) row(GlyphIcon(occupancyGlyph(o), size: 20), occupancyText(o), label: cls),
                for (final f in d.features)
                  // OJP lists Wi-Fi twice (hotspot and FreeSurf), with different texts: both are kept.
                  if (seen.add(featureLabel(f)))
                    row(switch (glyphFor(f.code)) {
                      final g? => GlyphIcon(g, size: 20),
                      null => Icon(
                        pickIcon(context, Icons.info_outline, CupertinoIcons.info),
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                    }, featureLabel(f)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
