import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../data/formation.dart';
import '../l10n/l10n.dart';
import 'adaptive.dart';
import 'train_features.dart';
import 'train_glyphs.dart';

/// A train's coaches at one stop, laid out as along the platform: sector A on the left, with an
/// arrow for the direction the train leaves in. Pending: when the operator publishes them.
class FormationCard extends StatelessWidget {
  const FormationCard({super.key, required this.formation, this.stopRef});

  final Formation formation;

  /// The stop where the user gets on; else the first stop with coaches.
  final String? stopRef;

  /// Whether there is anything to show for [f].
  static bool hasContent(Formation f) =>
      (f.status == FormationStatus.available && f.at(null) != null) ||
      (f.status == FormationStatus.pending && f.availableFrom != null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final stop = formation.status == FormationStatus.available ? formation.at(stopRef) : null;
    final title = Text(t.formationTitle, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600));
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Material(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: stop == null
              ? Row(
                  children: [
                    Icon(pickIcon(context, Icons.schedule, CupertinoIcons.clock), size: 18, color: cs.onSurfaceVariant),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t.formationPending(_clock(formation.availableFrom!)))),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(header: true, child: title),
                    Text(
                      [stop.name, if (stop.platform case final p?) t.platform(p)].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                    const SizedBox(height: 10),
                    CoachStrip(stop: stop),
                    for (final d in stop.destinations.length > 1 ? stop.destinations : const <CoachDestination>[])
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          t.coachesTo(_range(stop, d), d.name),
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  static String _clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  /// The coach numbers of a destination's positions ("11–18"); positions where coaches have none.
  static String _range(FormationStop stop, CoachDestination d) {
    String label(int position) =>
        stop.coaches.where((c) => c.position == position).firstOrNull?.number ?? position.toString();
    return d.from == d.to ? label(d.from) : '${label(d.from)}–${label(d.to)}';
  }
}

/// The coaches in a row, scrolling sideways when the train is long.
class CoachStrip extends StatelessWidget {
  const CoachStrip({super.key, required this.stop});

  final FormationStop stop;

  static const coachWidth = 46.0;

  /// Locomotives are shorter than coaches (about 19 m against 27 m).
  static const locomotiveWidth = 36.0;

  /// A section without seats: a baggage coach, or what operators report as one, such as the engine
  /// module in the middle of a GTW. Narrow and plain, so the coaches with seats stand out.
  static const noSeatsWidth = 20.0;

  static double widthOf(Coach c) => switch (c.type) {
    CoachType.locomotive => locomotiveWidth,
    CoachType.baggage => noSeatsWidth,
    _ => coachWidth,
  };
  static const _gap = 3.0;

  /// Between units, where there is no way through: a wider gap.
  static const _unitGap = 10.0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.labelSmall;
    final coaches = stop.coaches.where((c) => c.type != CoachType.parked).toList();
    if (coaches.isEmpty) return const SizedBox.shrink();
    // The list comes front first. Shown as on the platform, sector A on the left: the front is on the
    // right when the train leaves towards the last sector.
    final first = coaches.first.sector, last = coaches.last.sector;
    final frontRight = first != null && last != null && first.compareTo(last) > 0;
    final shown = frontRight ? coaches.reversed.toList() : coaches;

    // What every coach with seats offers says nothing about where to board: said once, below.
    final seated = coaches.where((c) => c.type != CoachType.locomotive && c.type != CoachType.baggage).toList();
    final common = seated.length > 1
        ? seated.map((c) => c.offers).reduce((a, b) => a.intersection(b))
        : const <CoachOffer>{};
    // Three icons fit a row; every tile keeps room for as many rows as the fullest coach needs.
    final iconRows = coaches.map((c) => (CoachTile.iconsOf(c, common).length.clamp(0, 6) + 2) ~/ 3).fold(0, max);
    final apart = [for (var i = 0; i < shown.length - 1; i++) _separated(shown[i], shown[i + 1], frontRight)];
    final gaps = [for (final a in apart) a ? _unitGap : _gap];
    // A locomotive at the end of its unit faces out of it, whichever way the train goes; one alone or
    // in the middle points where the train goes.
    bool facesLeft(int i) {
      final left = i > 0 && !apart[i - 1], right = i < apart.length && !apart[i];
      return left == right ? !frontRight : right;
    }

    // Sector letters over the coaches in each sector.
    final sectors = <(String, double)>[];
    for (final (i, c) in shown.indexed) {
      final width = widthOf(c) + (i < gaps.length ? gaps[i] : 0);
      if (sectors.isNotEmpty && sectors.last.$1 == (c.sector ?? '')) {
        sectors[sectors.length - 1] = (sectors.last.$1, sectors.last.$2 + width);
      } else {
        sectors.add((c.sector ?? '', width));
      }
    }
    final arrow = Icon(
      frontRight
          ? pickIcon(context, Icons.arrow_forward, CupertinoIcons.arrow_right)
          : pickIcon(context, Icons.arrow_back, CupertinoIcons.arrow_left),
      size: 16,
      color: cs.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: t.directionOfTravel,
          excludeSemantics: true,
          child: Row(
            mainAxisAlignment: frontRight ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              if (!frontRight) ...[arrow, const SizedBox(width: 4)],
              Text(t.directionOfTravel, style: small?.copyWith(color: cs.onSurfaceVariant)),
              if (frontRight) ...[const SizedBox(width: 4), arrow],
            ],
          ),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // Start at the front of the train, where it is on the right.
          reverse: frontRight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sectors.any((s) => s.$1.isNotEmpty))
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final (name, width) in sectors)
                        SizedBox(
                          width: width,
                          child: Text(
                            name,
                            textAlign: TextAlign.center,
                            style: small?.copyWith(fontWeight: FontWeight.w700, color: cs.onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, c) in shown.indexed) ...[
                    CoachTile(coach: c, iconRows: iconRows, hidden: common, facesLeft: facesLeft(i)),
                    if (i < gaps.length) SizedBox(width: gaps[i]),
                  ],
                ],
              ),
            ],
          ),
        ),
        if (common.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${t.allCoaches}:', style: small?.copyWith(color: cs.onSurfaceVariant)),
                for (final o in CoachTile.offerOrder)
                  if (common.contains(o))
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GlyphIcon(CoachTile.offerGlyph(o), size: 13),
                        const SizedBox(width: 4),
                        Text(CoachTile.offerLabel(o), style: small?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
              ],
            ),
          ),
      ],
    );
  }

  /// Whether [a] and its neighbour [b] (as shown, left to right) belong to different units.
  static bool _separated(Coach a, Coach b, bool frontRight) =>
      frontRight ? (a.noPassageAhead || b.noPassageBehind) : (a.noPassageBehind || b.noPassageAhead);
}

/// One coach: its class (or what it is), its number, and below the icons of what it has room for.
class CoachTile extends StatelessWidget {
  const CoachTile({super.key, required this.coach, this.iconRows = 2, this.facesLeft = false, this.hidden = const {}});

  final Coach coach;

  /// Rows kept for the icons under the coach (three a row), the same for all coaches of a strip.
  final int iconRows;

  /// Which way a locomotive's icon points, as shown.
  final bool facesLeft;

  /// Offers not drawn under the coach, since the strip says them once for all coaches.
  final Set<CoachOffer> hidden;

  /// The yellow band of first-class coaches, as painted above the doors on Swiss trains.
  static const firstClassBand = Color(0xFFF2C230);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = coach;
    final kind = _tileGlyph(c);
    final icons = iconsOf(c, hidden);
    final locomotive = c.type == CoachType.locomotive;
    final body = Container(
      width: CoachStrip.widthOf(c),
      height: 32,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: locomotive || c.type == CoachType.baggage
            ? Color.alphaBlend(cs.onSurface.withValues(alpha: 0.12), cs.surface)
            : cs.surface,
        borderRadius: BorderRadius.circular(locomotive ? 12 : 6),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: [
          Container(height: 3, color: c.firstClass && !c.closed ? firstClassBand : Colors.transparent),
          Expanded(
            child: Center(
              child: c.closed
                  ? GlyphIcon(TrainGlyph.closed, size: 15, color: cs.onSurfaceVariant)
                  : kind != null
                  ? Transform.flip(
                      flipX: locomotive && facesLeft,
                      child: GlyphIcon(kind, size: locomotive ? 20 : 15, color: cs.onSurface),
                    )
                  : Text(
                      c.classes.isEmpty ? '' : c.classes.join('/'),
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, height: 1),
                    ),
            ),
          ),
          if (c.number case final n? when !locomotive)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                n,
                style: theme.textTheme.labelSmall?.copyWith(fontSize: 9, height: 1, color: cs.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
    return Tooltip(
      message: label(c),
      child: Semantics(
        label: label(c),
        excludeSemantics: true,
        child: Opacity(
          opacity: c.closed ? 0.45 : 1,
          child: SizedBox(
            width: CoachStrip.widthOf(c),
            child: Column(
              children: [
                body,
                if (iconRows > 0) const SizedBox(height: 4),
                SizedBox(
                  height: iconRows * 15.0,
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 2,
                    runSpacing: 2,
                    children: [for (final g in icons.take(6)) GlyphIcon(g, size: 13)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static List<CoachOffer> offersOf(Coach c) => [
    for (final o in offerOrder)
      if (c.offers.contains(o)) o,
  ];

  /// Most useful at the platform first.
  static const offerOrder = [
    CoachOffer.wheelchair,
    CoachOffer.stroller,
    CoachOffer.bicycleReservation,
    CoachOffer.bicycle,
    CoachOffer.family,
    CoachOffer.business,
    CoachOffer.lowFloor,
  ];

  /// What stands on the coach instead of its class: a coach with seats of a class shows the class, and
  /// what else it is goes under it with the offers.
  static TrainGlyph? _tileGlyph(Coach c) => switch (c.type) {
    CoachType.sleeper => TrainGlyph.sleeper,
    CoachType.couchette => TrainGlyph.couchette,
    CoachType.locomotive => TrainGlyph.locomotive,
    CoachType.restaurant || CoachType.family when c.classes.isEmpty => _kindGlyph(c),
    _ => null,
  };

  static TrainGlyph? _kindGlyph(Coach c) => switch (c.type) {
    CoachType.restaurant => TrainGlyph.restaurant,
    CoachType.family => TrainGlyph.playArea,
    _ => null,
  };

  /// The icons under a coach: what it is, when its class stands on it, then what it offers but [hidden].
  static List<TrainGlyph> iconsOf(Coach c, Set<CoachOffer> hidden) => [
    if (c.classes.isNotEmpty) ?_kindGlyph(c),
    for (final o in offersOf(c))
      if (!hidden.contains(o) && !(o == CoachOffer.family && c.type == CoachType.family)) offerGlyph(o),
  ];

  static TrainGlyph offerGlyph(CoachOffer o) => switch (o) {
    CoachOffer.wheelchair => TrainGlyph.wheelchairSpace,
    CoachOffer.stroller => TrainGlyph.stroller,
    CoachOffer.bicycle => TrainGlyph.bike,
    CoachOffer.bicycleReservation => TrainGlyph.bikeReservation,
    CoachOffer.family => TrainGlyph.familyZone,
    CoachOffer.business => TrainGlyph.businessZone,
    CoachOffer.lowFloor => TrainGlyph.stepFree,
  };

  /// What a screen reader says, and the tooltip: "Coach 11, 1st class, bicycles".
  static String label(Coach c) => [
    if (c.number case final n?) t.coachNumber(n),
    switch (c.type) {
      CoachType.restaurant => t.coachRestaurant,
      CoachType.family => t.coachFamily,
      CoachType.sleeper => t.coachSleeper,
      CoachType.couchette => t.coachCouchette,
      CoachType.baggage => t.coachNoSeats,
      CoachType.locomotive => t.coachLocomotive,
      _ => null,
    },
    if (c.classes.contains(1)) t.firstClass,
    if (c.classes.contains(2)) t.secondClass,
    for (final o in offerOrder)
      if (c.offers.contains(o)) offerLabel(o),
    if (c.closed) t.coachClosed,
  ].nonNulls.join(', ');

  static String offerLabel(CoachOffer o) => switch (o) {
    CoachOffer.wheelchair => t.offerWheelchair,
    CoachOffer.stroller => t.offerStroller,
    CoachOffer.bicycle => t.offerBicycle,
    CoachOffer.bicycleReservation => t.offerBicycleReservation,
    CoachOffer.family => t.offerFamily,
    CoachOffer.business => t.offerBusiness,
    CoachOffer.lowFloor => t.offerLowFloor,
  };
}
