import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_climate.dart';
import 'package:field_notes/features/garden/scene/meadow_falls.dart';
import 'package:field_notes/features/garden/scene/meadow_snow.dart';
import 'package:field_notes/features/garden/scene/meadow_water.dart';

export 'package:field_notes/features/garden/scene/meadow_climate.dart';
export 'package:field_notes/features/garden/scene/meadow_falls.dart';
export 'package:field_notes/features/garden/scene/meadow_snow.dart';

enum MeadowRole {
  m0,
  m0b,
  m1t,
  m1b,
  r1,
  r2,
  snow,
  lit,
  shade,
  m1d,
  rS,
  rL,
  scr,
  fo1,
  fo2,
  fo3,
  wf,
  wfHi,
  fog,
  lkHi,
  wetRock,
}

enum MeadowVerb { move, line, quad, cubic, close }

class MeadowSegment {
  const MeadowSegment.move(this.to)
    : verb = MeadowVerb.move,
      control1 = null,
      control2 = null;

  const MeadowSegment.line(this.to)
    : verb = MeadowVerb.line,
      control1 = null,
      control2 = null;

  const MeadowSegment.quad(Offset control, this.to)
    : verb = MeadowVerb.quad,
      control1 = control,
      control2 = null;

  const MeadowSegment.cubic(Offset first, Offset second, this.to)
    : verb = MeadowVerb.cubic,
      control1 = first,
      control2 = second;

  const MeadowSegment.close()
    : verb = MeadowVerb.close,
      to = Offset.zero,
      control1 = null,
      control2 = null;

  final MeadowVerb verb;
  final Offset to;
  final Offset? control1;
  final Offset? control2;
}

sealed class MeadowGeometry {
  const MeadowGeometry();
}

class MeadowOutline extends MeadowGeometry {
  const MeadowOutline(this.segments);

  factory MeadowOutline.polygon(List<Offset> points) =>
      MeadowOutline(List<MeadowSegment>.unmodifiable(meadowPolygon(points)));

  factory MeadowOutline.polyline(List<Offset> points) =>
      MeadowOutline(List<MeadowSegment>.unmodifiable(meadowPolyline(points)));

  final List<MeadowSegment> segments;
}

List<MeadowSegment> meadowPolyline(List<Offset> points) => <MeadowSegment>[
  MeadowSegment.move(points.first),
  for (final Offset point in points.skip(1)) MeadowSegment.line(point),
];

List<MeadowSegment> meadowPolygon(List<Offset> points) => <MeadowSegment>[
  ...meadowPolyline(points),
  const MeadowSegment.close(),
];

class MeadowEllipse extends MeadowGeometry {
  const MeadowEllipse({
    required this.centre,
    required this.radiusX,
    required this.radiusY,
    this.rotation = 0,
  });

  final Offset centre;
  final double radiusX;
  final double radiusY;
  final double rotation;
}

class MeadowShadeStop {
  const MeadowShadeStop(this.offset, this.opacity, {this.role, this.colour})
    : assert((role == null) != (colour == null));

  final double offset;
  final double opacity;
  final MeadowRole? role;
  final Color? colour;
}

class MeadowShade {
  const MeadowShade.vertical({
    required this.from,
    required this.to,
    required this.stops,
  }) : radial = false;

  const MeadowShade.radial({required this.stops})
    : radial = true,
      from = 0,
      to = 0;

  final bool radial;
  final double from;
  final double to;
  final List<MeadowShadeStop> stops;
}

class MeadowShape {
  const MeadowShape.fill(
    this.geometry, {
    this.role,
    this.colour,
    this.opacity = 1,
    this.onlyOver = false,
  }) : assert((role == null) != (colour == null)),
       strokeWidth = null,
       dash = const <double>[],
       rounded = false,
       shade = null;

  const MeadowShape.stroke(
    this.geometry, {
    required double width,
    this.role,
    this.colour,
    this.opacity = 1,
    this.dash = const <double>[],
    this.rounded = false,
  }) : assert((role == null) != (colour == null)),
       strokeWidth = width,
       onlyOver = false,
       shade = null;

  const MeadowShape.shaded(this.geometry, MeadowShade this.shade)
    : role = null,
      colour = null,
      opacity = 1,
      strokeWidth = null,
      dash = const <double>[],
      rounded = false,
      onlyOver = false;

  final MeadowGeometry geometry;
  final MeadowRole? role;
  final Color? colour;
  final double opacity;
  final double? strokeWidth;
  final List<double> dash;
  final bool rounded;
  final bool onlyOver;
  final MeadowShade? shade;

  bool get isStroke => strokeWidth != null;
}

class MeadowShapeGroup {
  const MeadowShapeGroup({required this.shapes, this.opacity = 1, this.clip});

  final List<MeadowShape> shapes;
  final double opacity;
  final List<Offset>? clip;
}

class MeadowRgb {
  const MeadowRgb(this.red, this.green, this.blue);

  final double red;
  final double green;
  final double blue;

  MeadowRgb mix(MeadowRgb other, double k) => MeadowRgb(
    red + (other.red - red) * k,
    green + (other.green - green) * k,
    blue + (other.blue - blue) * k,
  );

  MeadowRgb scale(double k) => MeadowRgb(red * k, green * k, blue * k);

  Color toColour() =>
      Color.fromARGB(255, _channel(red), _channel(green), _channel(blue));

  static int _channel(double v) => v.clamp(0.0, 255.0).round();

  @override
  bool operator ==(Object other) =>
      other is MeadowRgb &&
      other.red == red &&
      other.green == green &&
      other.blue == blue;

  @override
  int get hashCode => Object.hash(red, green, blue);

  @override
  String toString() => 'MeadowRgb($red, $green, $blue)';
}

const int _ridgePoints = 129;
const double _ridgeLeft = -20;
const double _ridgeSpan = 1440;
const double _rangeFloor = 350;
const double _massifGradientBottom = 330;

class MeadowRange {
  const MeadowRange({
    required this.heights,
    required this.top,
    required this.bottom,
    required this.ridge,
    required this.peaks,
    required this.topRole,
    required this.bottomRole,
    required this.gradientTop,
    required this.gradientBottom,
  });

  final List<double> heights;
  final double top;
  final double bottom;
  final List<Offset> ridge;
  final List<int> peaks;
  final MeadowRole topRole;
  final MeadowRole bottomRole;
  final double gradientTop;
  final double gradientBottom;

  List<Offset> get outline => List<Offset>.unmodifiable(<Offset>[
    const Offset(_ridgeLeft, _rangeFloor),
    ...ridge,
    const Offset(_ridgeLeft + _ridgeSpan, _rangeFloor),
  ]);

  double ridgeAt(double x) {
    final double t = (x - _ridgeLeft) / _ridgeSpan * (_ridgePoints - 1);
    final int i = t.floor().clamp(0, _ridgePoints - 2);
    final double k = t - i;
    return ridge[i].dy + (ridge[i + 1].dy - ridge[i].dy) * k;
  }
}

class MeadowFacets {
  const MeadowFacets({
    required this.left,
    required this.right,
    required this.litTop,
    required this.litBottom,
    required this.shadeTop,
    required this.shadeBottom,
  });

  final List<MeadowOutline> left;
  final List<MeadowOutline> right;
  final double litTop;
  final double litBottom;
  final double shadeTop;
  final double shadeBottom;
}

class MeadowFogBand {
  const MeadowFogBand({required this.rect, required this.strength});

  static const List<double> stops = <double>[0, 0.62, 1];
  static const List<double> opacities = <double>[0, 0.8, 0.9];

  final Rect rect;
  final double strength;
}

double _skirt(MeadowRange massif, List<double> phases, double x) => math.max(
  massif.ridgeAt(x) + 22,
  326 -
      (40 +
          20 * math.sin(x / 150 + phases[0]) +
          11 * math.sin(x / 47 + phases[1]) +
          6 * math.sin(x / 19 + phases[2])),
);

List<MeadowSegment> _spike(double x, double base, double height, double w) =>
    meadowPolygon(<Offset>[
      Offset(x - w / 2, base),
      Offset(x, base - height),
      Offset(x + w / 2, base),
    ]);

const int _climateSalt = 0x9E3779B9;
const int _lakeTopSamples = 145;
const double _lakeTopStep = 10;
const double _skirtStep = 8;
const double _subdivision = 18;
const double _fanClearance = 30;
const double _fanFace = 45;

double _exported(double v) => (v * 10).round() / 10;

Offset _exportedPoint(Offset p) => Offset(_exported(p.dx), _exported(p.dy));

Offset _drawnPoint(Offset p) => Offset(meadowTenth(p.dx), meadowTenth(p.dy));

List<MeadowSegment> _exportedSegments(List<MeadowSegment> segments) =>
    <MeadowSegment>[
      for (final MeadowSegment s in segments)
        switch (s.verb) {
          MeadowVerb.move => MeadowSegment.move(_exportedPoint(s.to)),
          MeadowVerb.line => MeadowSegment.line(_exportedPoint(s.to)),
          MeadowVerb.quad => MeadowSegment.quad(
            _exportedPoint(s.control1!),
            _exportedPoint(s.to),
          ),
          MeadowVerb.cubic => MeadowSegment.cubic(
            _exportedPoint(s.control1!),
            _exportedPoint(s.control2!),
            _exportedPoint(s.to),
          ),
          MeadowVerb.close => const MeadowSegment.close(),
        },
    ];

List<MeadowSegment> _warpSegments(
  List<MeadowSegment> segments,
  MeadowWarp warp,
) {
  Offset mapped(double x, double y) => _drawnPoint(warp.apply(x, y));
  final List<MeadowSegment> out = <MeadowSegment>[];
  Offset? last;
  for (final MeadowSegment s in segments) {
    switch (s.verb) {
      case MeadowVerb.close:
        out.add(const MeadowSegment.close());
      case MeadowVerb.quad:
        out.add(
          MeadowSegment.quad(
            mapped(s.control1!.dx, s.control1!.dy),
            mapped(s.to.dx, s.to.dy),
          ),
        );
        last = s.to;
      case MeadowVerb.cubic:
        out.add(
          MeadowSegment.cubic(
            mapped(s.control1!.dx, s.control1!.dy),
            mapped(s.control2!.dx, s.control2!.dy),
            mapped(s.to.dx, s.to.dy),
          ),
        );
        last = s.to;
      case MeadowVerb.move:
        out.add(MeadowSegment.move(mapped(s.to.dx, s.to.dy)));
        last = s.to;
      case MeadowVerb.line:
        final Offset? from = last;
        if (from != null) {
          final int steps = math.max(
            1,
            ((s.to.dx - from.dx).abs() / _subdivision).ceil(),
          );
          for (int k = 1; k < steps; k++) {
            out.add(
              MeadowSegment.line(
                mapped(
                  meadowLerp(from.dx, s.to.dx, k / steps),
                  meadowLerp(from.dy, s.to.dy, k / steps),
                ),
              ),
            );
          }
        }
        out.add(MeadowSegment.line(mapped(s.to.dx, s.to.dy)));
        last = s.to;
    }
  }
  return List<MeadowSegment>.unmodifiable(out);
}

List<Offset> _pointsOf(List<MeadowSegment> segments) => <Offset>[
  for (final MeadowSegment s in segments)
    if (s.verb == MeadowVerb.move || s.verb == MeadowVerb.line) s.to,
];

MeadowOutline _outlineOf(MeadowGeometry geometry) => switch (geometry) {
  MeadowOutline() => geometry,
  MeadowEllipse() => throw ArgumentError.value(
    geometry,
    'geometry',
    'a warped mountain shape must be an outline',
  ),
};

MeadowShape _warpShape(MeadowShape shape, MeadowWarp warp) {
  final MeadowOutline warped = MeadowOutline(
    _warpSegments(_exportedSegments(_outlineOf(shape.geometry).segments), warp),
  );
  final double? width = shape.strokeWidth;
  return width == null
      ? MeadowShape.fill(
          warped,
          role: shape.role,
          colour: shape.colour,
          opacity: shape.opacity,
        )
      : MeadowShape.stroke(
          warped,
          width: width,
          role: shape.role,
          colour: shape.colour,
          opacity: shape.opacity,
          dash: shape.dash,
          rounded: shape.rounded,
        );
}

MeadowRange _warpRange(MeadowRange range, MeadowWarp warp) {
  final List<Offset> ridge = List<Offset>.unmodifiable(<Offset>[
    for (final Offset p in range.ridge)
      warp.apply(_exported(p.dx), _exported(p.dy)),
  ]);
  final double top = ridge.map((Offset p) => p.dy).reduce(math.min);
  return MeadowRange(
    heights: range.heights,
    top: top,
    bottom: range.bottom,
    ridge: ridge,
    peaks: range.peaks,
    topRole: range.topRole,
    bottomRole: range.bottomRole,
    gradientTop: top,
    gradientBottom: range.gradientBottom,
  );
}

MeadowFacets _warpFacets(MeadowFacets facets, MeadowWarp warp) {
  List<MeadowOutline> each(List<MeadowOutline> outlines) =>
      List<MeadowOutline>.unmodifiable(<MeadowOutline>[
        for (final MeadowOutline outline in outlines)
          MeadowOutline(
            _warpSegments(_exportedSegments(outline.segments), warp),
          ),
      ]);
  final double middle = warp.apply(700, _exported(facets.litTop)).dy;
  return MeadowFacets(
    left: each(facets.left),
    right: each(facets.right),
    litTop: middle,
    litBottom: facets.litBottom,
    shadeTop: middle,
    shadeBottom: facets.shadeBottom,
  );
}

List<Offset?> _feet(MeadowFacets facets) => <Offset?>[
  for (final MeadowOutline outline in facets.left)
    _pointsOf(outline.segments).lastOrNull,
];

List<MeadowShape> _gappedSkirt(
  List<MeadowShape> skirt,
  List<MeadowFall> falls,
) {
  bool clear(List<Offset> points) {
    if (points.isEmpty) {
      return true;
    }
    final double low = points.map((Offset p) => p.dx).reduce(math.min);
    final double high = points.map((Offset p) => p.dx).reduce(math.max);
    return falls.every(
      (MeadowFall fall) =>
          high < fall.gapX - fall.gapHalf || low > fall.gapX + fall.gapHalf,
    );
  }

  return List<MeadowShape>.unmodifiable(<MeadowShape>[
    for (int k = 0; k < skirt.length; k++)
      if (k == 0)
        skirt[k]
      else
        () {
          final List<MeadowSegment> kept = <MeadowSegment>[];
          List<MeadowSegment> part = <MeadowSegment>[];
          void flush() {
            if (part.isNotEmpty && clear(_pointsOf(part))) {
              kept.addAll(part);
            }
            part = <MeadowSegment>[];
          }

          for (final MeadowSegment s in _outlineOf(
            skirt[k].geometry,
          ).segments) {
            if (s.verb == MeadowVerb.move) {
              flush();
            }
            part.add(s);
          }
          flush();
          return MeadowShape.fill(
            MeadowOutline(List<MeadowSegment>.unmodifiable(kept)),
            role: skirt[k].role,
            colour: skirt[k].colour,
            opacity: skirt[k].opacity,
          );
        }(),
  ]);
}

class MeadowMountainDraft {
  const MeadowMountainDraft({
    required this.far,
    required this.high,
    required this.massif,
    required this.highFacets,
    required this.massifFacets,
    required this.highGullies,
    required this.strata,
    required this.massifGullies,
    required this.skirtPhases,
    required this.skirtLine,
    required this.skirt,
    required this.fogBands,
  });

  final MeadowRange far;
  final MeadowRange high;
  final MeadowRange massif;
  final MeadowFacets highFacets;
  final MeadowFacets massifFacets;
  final MeadowShape highGullies;
  final MeadowShapeGroup strata;
  final MeadowShape massifGullies;
  final List<double> skirtPhases;
  final List<Offset> skirtLine;
  final List<MeadowShape> skirt;
  final List<MeadowFogBand> fogBands;

  MeadowMountains rebalance({required int seed, required MeadowWater water}) {
    final MeadowRandom random = MeadowRandom(
      (seed ^ _climateSalt) & 0xFFFFFFFF,
    );
    final double temperature = random.next();
    final double moisture = random.next();
    final MeadowComposer composer = MeadowComposer.draw(random);
    final MeadowClimate climate = MeadowClimate.of(
      temperature: temperature,
      moisture: moisture,
      composition: composer.composition,
    );
    final MeadowWarp massifWarp = MeadowWarp.massif(composer);
    final MeadowWarp highWarp = MeadowWarp.high(
      composer.highScaleFor(_exported(high.top)),
    );
    final MeadowRange warpedMassif = _warpRange(massif, massifWarp);
    final MeadowRange warpedHigh = _warpRange(high, highWarp);
    final MeadowFacets warpedMassifFacets = _warpFacets(
      massifFacets,
      massifWarp,
    );
    final MeadowFacets warpedHighFacets = _warpFacets(highFacets, highWarp);
    final List<MeadowShape> warpedStrata = <MeadowShape>[
      for (final MeadowShape shape in strata.shapes)
        _warpShape(shape, massifWarp),
    ];

    final List<MeadowBed> beds = List<MeadowBed>.unmodifiable(<MeadowBed>[
      for (int i = 0; i < strata.shapes.length; i++)
        if (strata.shapes[i].role == MeadowRole.rL)
          MeadowBed.of(
            _pointsOf(_outlineOf(warpedStrata[i].geometry).segments)
                .skip(1)
                .toList(),
            width: _exported(strata.shapes[i].strokeWidth ?? 2),
          ),
    ]);
    final List<MeadowBed> highBeds = meadowPseudoBeds(
      random,
      beds,
      top: warpedHigh.top,
      bottom: meadowHighBase,
    );
    final MeadowStructure highStructure = MeadowStructure.of(
      ridge: warpedHigh.ridge,
      peaks: warpedHigh.peaks,
      feet: _feet(warpedHighFacets),
      bottom: warpedHigh.bottom,
    );
    final MeadowStructure massifStructure = MeadowStructure.of(
      ridge: warpedMassif.ridge,
      peaks: warpedMassif.peaks,
      feet: _feet(warpedMassifFacets),
      bottom: warpedMassif.bottom,
    );
    final MeadowSnow farSnow = MeadowSnow.build(
      ridge: <Offset>[for (final Offset p in far.ridge) _exportedPoint(p)],
      structure: MeadowStructure.none,
      snowline: climate.snowlineFar,
      random: random,
      style: MeadowSnowStyle.far,
      beds: null,
    );
    final MeadowSnow highSnow = MeadowSnow.build(
      ridge: warpedHigh.ridge,
      structure: highStructure,
      snowline: climate.snowlineHigh,
      random: random,
      style: MeadowSnowStyle.high,
      beds: highBeds,
    );
    final MeadowSnow massifSnow = MeadowSnow.build(
      ridge: warpedMassif.ridge,
      structure: massifStructure,
      snowline: climate.snowlineMassif,
      random: random,
      style: MeadowSnowStyle.massif,
      beds: beds,
    );

    final MeadowSampled skirtGrid = MeadowSampled(
      List<double>.unmodifiable(<double>[
        for (final Offset p in skirtLine) _exported(p.dy),
      ]),
      left: skirtLine.first.dx,
      step: _skirtStep,
    );
    final MeadowSampled lakeTop = MeadowSampled(
      List<double>.unmodifiable(<double>[
        for (int i = 0; i < _lakeTopSamples; i++)
          _exported(water.lakeTopAt(-20.0 + _lakeTopStep * i)),
      ]),
      left: -20,
      step: _lakeTopStep,
    );
    final List<double> lakeXs = <double>[
      for (final Offset p in water.lakeOutline) _exported(p.dx),
    ];
    final double lakeMid =
        (lakeXs.reduce(math.min) + lakeXs.reduce(math.max)) / 2;
    final List<MeadowFall> falls = meadowFalls(
      MeadowFallSetting(
        seed: seed,
        water: water,
        skirt: skirtGrid,
        lakeTop: lakeTop,
        lakeMid: lakeMid,
        structure: massifStructure,
        snow: massifSnow,
        beds: beds,
        moisture: moisture,
      ),
      random,
    );

    final List<(Offset, Offset, Offset)> fanSites = <(Offset, Offset, Offset)>[
      for (final MeadowSaddle s in massifStructure.saddles)
        if (meadowGullyMouth(s, skirtGrid) case final Offset mouth
            when falls.every(
                  (MeadowFall fall) =>
                      (mouth.dx - fall.gapX).abs() > _fanClearance,
                ) &&
                mouth.dy - s.at.dy > _fanFace)
          (s.at, meadowUnit(s.at, s.end), mouth),
    ];
    final List<MeadowShape> fans = <MeadowShape>[
      for (final (Offset, Offset, Offset) site in fanSites)
        () {
          final (Offset at, Offset dir, Offset mouth) = site;
          final double h =
              meadowLerp(14, 24, random.next()) *
              math.min(1, (mouth.dy - at.dy) / 110);
          final Offset apex = Offset(
            mouth.dx - dir.dx * h,
            mouth.dy - dir.dy * h,
          );
          final double b = mouth.dy + 4;
          final double w = h * meadowLerp(1.1, 1.45, random.next());
          return MeadowShape.fill(
            MeadowOutline(
              List<MeadowSegment>.unmodifiable(<MeadowSegment>[
                MeadowSegment.move(Offset(mouth.dx - w, b)),
                MeadowSegment.cubic(
                  Offset(mouth.dx - w * 0.45, b - h * 0.2),
                  Offset(apex.dx - 3, apex.dy + h * 0.15),
                  apex,
                ),
                MeadowSegment.cubic(
                  Offset(apex.dx + 3, apex.dy + h * 0.15),
                  Offset(mouth.dx + w * 0.45, b - h * 0.2),
                  Offset(mouth.dx + w, b),
                ),
                const MeadowSegment.close(),
              ]),
            ),
            role: MeadowRole.scr,
            opacity: 0.55,
          );
        }(),
    ];

    return MeadowMountains(
      far: far,
      high: warpedHigh,
      massif: warpedMassif,
      highFacets: warpedHighFacets,
      massifFacets: warpedMassifFacets,
      snow: MeadowMountainSnow(
        far: farSnow,
        high: highSnow,
        massif: massifSnow,
      ),
      highGullies: _warpShape(highGullies, highWarp),
      strata: MeadowShapeGroup(
        shapes: List<MeadowShape>.unmodifiable(warpedStrata),
        clip: warpedMassif.outline,
      ),
      scree: MeadowShapeGroup(shapes: List<MeadowShape>.unmodifiable(fans)),
      couloirs: const <MeadowShape>[],
      massifGullies: _warpShape(massifGullies, massifWarp),
      skirtPhases: skirtPhases,
      skirtLine: skirtLine,
      skirtRange: massif,
      skirt: _gappedSkirt(skirt, falls),
      falls: falls,
      fogBands: fogBands,
      climate: climate,
    );
  }
}

class MeadowMountains {
  const MeadowMountains({
    required this.far,
    required this.high,
    required this.massif,
    required this.highFacets,
    required this.massifFacets,
    required this.snow,
    required this.highGullies,
    required this.strata,
    required this.scree,
    required this.couloirs,
    required this.massifGullies,
    required this.skirtPhases,
    required this.skirtLine,
    required this.skirtRange,
    required this.skirt,
    required this.falls,
    required this.fogBands,
    required this.climate,
  });

  static MeadowMountainDraft build(MeadowRandom random, MeadowWater water) {
    final double farTop = random.between(100, 135);
    final MeadowRange far = _range(
      random,
      rough: 0.6,
      top: farTop,
      bottom: 246,
      power: 1.1,
      topRole: MeadowRole.m0,
      bottomRole: MeadowRole.m0b,
      gradientBottom: 246,
    );
    final double highTop = random.between(48, 86);
    final MeadowRange high = _range(
      random,
      rough: 0.55,
      top: highTop,
      bottom: 258,
      power: 1.5,
      topRole: MeadowRole.m1t,
      bottomRole: MeadowRole.m1b,
      gradientBottom: 258,
    );
    final double massifTop = random.between(96, 132);
    final MeadowRange massif = _range(
      random,
      rough: 0.52,
      top: massifTop,
      bottom: 288,
      power: 1.15,
      topRole: MeadowRole.r1,
      bottomRole: MeadowRole.r2,
      gradientBottom: _massifGradientBottom,
    );
    final MeadowFacets highFacets = _facets(
      random,
      high,
      litReach: 0.7,
      shadeReach: 0.75,
    );
    final MeadowFacets massifFacets = _facets(
      random,
      massif,
      litReach: 0.9,
      shadeReach: 0.95,
    );

    random
      ..next()
      ..next()
      ..next();
    for (double x = 1420; x >= -20; x -= 12) {
      if (random.next() < 0.2) {
        random.next();
      }
    }

    final List<double> skirtPhases = List<double>.unmodifiable(<double>[
      for (int i = 0; i < 3; i++) random.between(0, 6),
    ]);
    double skirtAt(double x) => _skirt(massif, skirtPhases, x);

    final double tiltSign = random.next() < 0.5 ? -1 : 1;
    final double tilt = math.tan(
      tiltSign * random.between(10, 22) * math.pi / 180,
    );
    final double spacing = random.between(7, 11);
    final List<MeadowShape> strata = <MeadowShape>[];
    for (int k = -70; k < 90; k++) {
      final double y0 = 100 + k * spacing + random.between(-2, 2);
      final List<Offset> points = <Offset>[
        Offset(-40, y0 - tilt * 740),
        for (double x = -40; x <= 1440; x += 80)
          Offset(x, y0 + tilt * (x - 700) + 3 * math.sin(x / 97 + k)),
      ];
      final List<double> dash = List<double>.unmodifiable(<double>[
        random.between(40, 220),
        random.between(20, 120),
        random.between(30, 160),
        random.between(10, 90),
      ]);
      if (k % 3 == 0) {
        strata.add(
          MeadowShape.stroke(
            MeadowOutline.polyline(points),
            role: MeadowRole.rL,
            width: random.between(1.6, 3.2),
            opacity: 0.2,
            dash: dash,
          ),
        );
      } else if (random.next() < 0.65) {
        strata.add(
          MeadowShape.stroke(
            MeadowOutline.polyline(points),
            role: MeadowRole.rS,
            width: random.between(1, 2),
            opacity: 0.3,
            dash: dash,
          ),
        );
      }
    }

    for (final int i in massif.peaks) {
      if (massif.ridge[i].dy >
          massif.top + (massif.bottom - massif.top) * 0.55) {
        continue;
      }
      final int count = 2 + (random.next() * 3).floor();
      for (int j = 0; j < count * 5; j++) {
        random.next();
      }
    }

    for (int i = 0; i < 14 * 3; i++) {
      random.next();
    }

    final List<Offset> skirtLine = List<Offset>.unmodifiable(<Offset>[
      for (double x = -20; x <= 1420; x += _skirtStep) Offset(x, skirtAt(x)),
    ]);
    final List<MeadowSegment> spikesA = <MeadowSegment>[];
    final List<MeadowSegment> spikesB = <MeadowSegment>[];
    for (double x = -10; x < 1410; x += random.between(3.2, 5.6)) {
      final double b = skirtAt(x) + random.between(1, 5);
      final double height = random.between(6, 13);
      final double w = height * random.between(0.38, 0.5);
      final List<MeadowSegment> spike = _spike(x, b, height, w);
      if (random.next() < 0.55) {
        spikesA.addAll(spike);
      } else {
        spikesB.addAll(spike);
      }
    }
    final List<MeadowSegment> rows = <MeadowSegment>[];
    for (double y = 0; y < 46; y += 5.5) {
      for (double x = -10; x < 1410; x += random.between(6, 11)) {
        final double b = skirtAt(x) + 8 + y + random.between(-2, 2);
        if (b > 346) {
          continue;
        }
        final double height = random.between(6, 11) * (1 + y / 60);
        rows.addAll(_spike(x, b, height, height * 0.46));
      }
    }
    final List<MeadowShape> skirt = List<MeadowShape>.unmodifiable(
      <MeadowShape>[
        MeadowShape.fill(
          MeadowOutline.polygon(<Offset>[
            const Offset(-20, _rangeFloor),
            ...skirtLine,
            const Offset(1420, _rangeFloor),
          ]),
          role: MeadowRole.fo1,
        ),
        MeadowShape.fill(
          MeadowOutline(List<MeadowSegment>.unmodifiable(spikesA)),
          role: MeadowRole.fo1,
        ),
        MeadowShape.fill(
          MeadowOutline(List<MeadowSegment>.unmodifiable(spikesB)),
          role: MeadowRole.fo2,
        ),
        MeadowShape.fill(
          MeadowOutline(List<MeadowSegment>.unmodifiable(rows)),
          role: MeadowRole.fo3,
          opacity: 0.75,
        ),
      ],
    );

    _passRetiredFalls(random, water: water, massif: massif, skirtAt: skirtAt);
    final MeadowShape highGullies = _gullies(random, high, MeadowRole.m1d, 0.4);
    final MeadowShape massifGullies = _gullies(
      random,
      massif,
      MeadowRole.rS,
      0.35,
    );

    return MeadowMountainDraft(
      far: far,
      high: high,
      massif: massif,
      highFacets: highFacets,
      massifFacets: massifFacets,
      highGullies: highGullies,
      strata: MeadowShapeGroup(
        shapes: List<MeadowShape>.unmodifiable(strata),
        clip: massif.outline,
      ),
      massifGullies: massifGullies,
      skirtPhases: skirtPhases,
      skirtLine: skirtLine,
      skirt: skirt,
      fogBands: List<MeadowFogBand>.unmodifiable(<MeadowFogBand>[
        MeadowFogBand(
          rect: Rect.fromLTWH(-20, far.bottom - 70, 1440, 80),
          strength: 1,
        ),
        MeadowFogBand(
          rect: Rect.fromLTWH(-20, high.bottom - 60, 1440, 70),
          strength: 0.6,
        ),
        const MeadowFogBand(
          rect: Rect.fromLTWH(-20, 296, 1440, 36),
          strength: 0.7,
        ),
      ]),
    );
  }

  final MeadowRange far;
  final MeadowRange high;
  final MeadowRange massif;
  final MeadowFacets highFacets;
  final MeadowFacets massifFacets;
  final MeadowMountainSnow snow;
  final MeadowShape highGullies;
  final MeadowShapeGroup strata;
  final MeadowShapeGroup scree;
  final List<MeadowShape> couloirs;
  final MeadowShape massifGullies;
  final List<double> skirtPhases;
  final List<Offset> skirtLine;
  final MeadowRange skirtRange;
  final List<MeadowShape> skirt;
  final List<MeadowFall> falls;
  final List<MeadowFogBand> fogBands;
  final MeadowClimate climate;

  double skirtAt(double x) => _skirt(skirtRange, skirtPhases, x);
}

void _passRetiredFalls(
  MeadowRandom random, {
  required MeadowWater water,
  required MeadowRange massif,
  required double Function(double x) skirtAt,
}) {
  final int count = 1 + (random.next() < 0.4 ? 1 : 0);
  final List<double> sites = <double>[];
  for (int i = 0; i < count; i++) {
    double? chosen;
    double? fallback;
    double fallbackGap = double.negativeInfinity;
    for (int tries = 0; chosen == null && tries < 30; tries++) {
      final double candidate = random.between(
        math.max(water.lakeLeftX + 90, 230),
        math.min(water.lakeRightX - 90, 1170),
      );
      final double gap = skirtAt(candidate) - massif.ridgeAt(candidate);
      final bool apart = sites.every(
        (double site) => (site - candidate).abs() > 260,
      );
      final bool overLake = water.lakeTopAt(candidate) < 400;
      if (apart && overLake && gap > (tries < 22 ? 85 : 50)) {
        chosen = candidate;
      } else if (apart && overLake && gap > fallbackGap) {
        fallback = candidate;
        fallbackGap = gap;
      }
    }
    final double? site = chosen ?? (i == 0 ? fallback : null);
    if (site == null) {
      continue;
    }
    for (int k = 0; k < 5; k++) {
      random.next();
    }
    sites.add(site);
  }
  for (int i = 0; i < sites.length * 2; i++) {
    random.next();
  }
}

List<double> _displace(MeadowRandom random, double rough) {
  List<double> heights = <double>[random.next(), random.next()];
  double amplitude = 1;
  while (heights.length < _ridgePoints) {
    final List<double> previous = heights;
    heights = <double>[
      for (int i = 0; i < previous.length - 1; i++) ...<double>[
        previous[i],
        (previous[i] + previous[i + 1]) / 2 + (random.next() - 0.5) * amplitude,
      ],
      previous.last,
    ];
    amplitude *= rough;
  }
  final double low = heights.reduce(math.min);
  final double peak = heights.reduce(math.max);
  return <double>[for (final double v in heights) (v - low) / (peak - low)];
}

MeadowRange _range(
  MeadowRandom random, {
  required double rough,
  required double top,
  required double bottom,
  required double power,
  required MeadowRole topRole,
  required MeadowRole bottomRole,
  required double gradientBottom,
}) {
  final List<double> heights = List<double>.unmodifiable(
    _displace(random, rough).map((double v) => math.pow(v, power).toDouble()),
  );
  return MeadowRange(
    heights: heights,
    top: top,
    bottom: bottom,
    ridge: List<Offset>.unmodifiable(<Offset>[
      for (int i = 0; i < heights.length; i++)
        Offset(
          _ridgeLeft + i * _ridgeSpan / (_ridgePoints - 1),
          bottom - heights[i] * (bottom - top),
        ),
    ]),
    peaks: List<int>.unmodifiable(_peaks(heights)),
    topRole: topRole,
    bottomRole: bottomRole,
    gradientTop: top,
    gradientBottom: gradientBottom,
  );
}

bool _isPeak(List<double> heights, int i) {
  if (heights[i] <= 0.3) {
    return false;
  }
  final int last = math.min(heights.length - 1, i + 6);
  for (int j = math.max(0, i - 6); j <= last; j++) {
    if (heights[j] > heights[i]) {
      return false;
    }
  }
  return true;
}

List<int> _peaks(List<double> heights) => <int>[
  for (int i = 3; i < heights.length - 3; i++)
    if (_isPeak(heights, i)) i,
];

MeadowFacets _facets(
  MeadowRandom random,
  MeadowRange range, {
  required double litReach,
  required double shadeReach,
}) {
  final List<Offset> crest = range.ridge;
  final List<int> peaks = range.peaks;
  final List<MeadowOutline> left = <MeadowOutline>[];
  final List<MeadowOutline> right = <MeadowOutline>[];
  for (int k = 0; k < peaks.length; k++) {
    final int i = peaks[k];
    final int lo = k > 0 ? peaks[k - 1] : 0;
    final int hi = k < peaks.length - 1 ? peaks[k + 1] : crest.length - 1;
    int valleyLeft = lo;
    for (int j = lo; j <= i; j++) {
      if (crest[j].dy > crest[valleyLeft].dy) {
        valleyLeft = j;
      }
    }
    int valleyRight = hi;
    for (int j = i; j <= hi; j++) {
      if (crest[j].dy > crest[valleyRight].dy) {
        valleyRight = j;
      }
    }
    final Offset foot = Offset(
      crest[i].dx + random.between(-70, 70),
      range.bottom + 40,
    );
    left.add(
      MeadowOutline.polygon(<Offset>[
        ...crest.sublist(valleyLeft, i + 1),
        foot,
      ]),
    );
    right.add(
      MeadowOutline.polygon(<Offset>[
        ...crest.sublist(i, valleyRight + 1),
        foot,
      ]),
    );
  }
  final double height = range.bottom - range.top;
  return MeadowFacets(
    left: List<MeadowOutline>.unmodifiable(left),
    right: List<MeadowOutline>.unmodifiable(right),
    litTop: range.top,
    litBottom: range.top + height * litReach,
    shadeTop: range.top,
    shadeBottom: range.top + height * shadeReach,
  );
}

MeadowShape _gullies(
  MeadowRandom random,
  MeadowRange range,
  MeadowRole role,
  double opacity,
) {
  final List<MeadowSegment> segments = <MeadowSegment>[];
  for (int i = 0; i < range.ridge.length; i++) {
    if (random.next() > 0.4 || i.isOdd) {
      continue;
    }
    final Offset q = range.ridge[i];
    final double length =
        random.between(10, 50) *
        (range.bottom - q.dy) /
        (range.bottom - range.top + 1);
    if (length < 5) {
      continue;
    }
    final Offset start = Offset(q.dx, q.dy + 1.5);
    final double bend = random.between(-4, 4);
    final double reach = random.between(-7, 7);
    segments
      ..add(MeadowSegment.move(start))
      ..add(
        MeadowSegment.quad(
          start + Offset(bend, length * 0.5),
          start + Offset(reach, length),
        ),
      );
  }
  return MeadowShape.stroke(
    MeadowOutline(List<MeadowSegment>.unmodifiable(segments)),
    role: role,
    width: 0.9,
    opacity: opacity,
    rounded: true,
  );
}
