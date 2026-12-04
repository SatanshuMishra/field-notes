import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/bloom_part_painter.dart';
import 'package:field_notes/design/flowers/flower_palette.dart';
import 'package:field_notes/design/flowers/garden_plant_geometry.dart';
import 'package:field_notes/design/flowers/garden_plant_spec.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';

import 'opening_easing.dart';
import 'opening_pose.dart';

const double openingSampleStep = 0.8;

const Color openingMoundFill = Color(0xFFA9875F);
const Color openingMoundInk = Color(0xFF5B4632);
const double openingMoundInkWidth = 2;
const Color openingTuftInk = FlowerColors.gardenLeafStroke;
const double openingTuftInkWidth = 1.6;

class OpeningPolyline {
  OpeningPolyline(List<Offset> points)
    : points = List<Offset>.unmodifiable(points),
      lengths = _cumulative(points);

  final List<Offset> points;
  final List<double> lengths;

  late final Path path = _pathThrough(points);

  double get length => lengths.last;

  Offset get first => points.first;
  Offset get last => points.last;

  OpeningPolyline reversed() => OpeningPolyline(points.reversed.toList());

  static List<double> _cumulative(List<Offset> points) {
    if (points.isEmpty) {
      throw ArgumentError.value(points, 'points', 'has no point');
    }
    final List<double> lengths = <double>[0];
    for (int i = 1; i < points.length; i++) {
      lengths.add(lengths.last + (points[i] - points[i - 1]).distance);
    }
    return List<double>.unmodifiable(lengths);
  }

  Offset pointAt(double along) {
    if (along <= 0) {
      return points.first;
    }
    if (along >= length) {
      return points.last;
    }
    int lo = 0;
    int hi = points.length - 1;
    while (hi - lo > 1) {
      final int mid = (lo + hi) >> 1;
      if (lengths[mid] < along) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final double span = lengths[hi] - lengths[lo];
    final double f = span == 0 ? 0 : (along - lengths[lo]) / span;
    return Offset.lerp(points[lo], points[hi], f)!;
  }

  Offset directionAt(double along) {
    final Offset behind = pointAt(
      math.max(
        0,
        math.min(length - _directionReach * 2, along) - _directionReach,
      ),
    );
    final Offset ahead = pointAt(
      math.min(length, math.max(_directionReach * 2, along) + _directionReach),
    );
    final Offset step = ahead - behind;
    final double distance = step.distance == 0 ? 1 : step.distance;
    return step / distance;
  }

  Offset travel(double along) {
    if (along <= length) {
      return pointAt(along);
    }
    return points.last + directionAt(length) * (along - length);
  }

  Path upTo(double along) {
    final Path partial = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      if (lengths[i] <= along) {
        partial.lineTo(points[i].dx, points[i].dy);
        continue;
      }
      final double span = lengths[i] - lengths[i - 1];
      final double f = span == 0 ? 0 : (along - lengths[i - 1]) / span;
      final Offset end = Offset.lerp(points[i - 1], points[i], f)!;
      partial.lineTo(end.dx, end.dy);
      break;
    }
    return partial;
  }

  Path? ribbon(double from, double to, {double? fillFrom, double? fillTo}) {
    final double lo = math.max(from, fillFrom ?? from);
    final double hi = math.min(to, fillTo ?? to);
    if (to - from < _shortestRibbon || hi - lo < _shortestRibbon) {
      return null;
    }
    final List<(Offset, double)> spine = <(Offset, double)>[
      (pointAt(lo), lo),
      for (int i = 0; i < points.length; i++)
        if (lengths[i] > lo && lengths[i] < hi) (points[i], lengths[i]),
      (pointAt(hi), hi),
    ];
    final List<Offset> left = <Offset>[];
    final List<Offset> right = <Offset>[];
    for (int i = 0; i < spine.length; i++) {
      final Offset before = spine[math.max(0, i - 1)].$1;
      final Offset after = spine[math.min(spine.length - 1, i + 1)].$1;
      final Offset along = after - before;
      final double distance = along.distance == 0 ? 1 : along.distance;
      final Offset unit = along / distance;
      final double share = (spine[i].$2 - from) / (to - from);
      final double half =
          _ribbonHalfWidth *
              math.pow(
                math.sin(math.pi * openingClamp01(share)),
                _ribbonTaper,
              ) +
          _ribbonFloor;
      final Offset normal = Offset(-unit.dy, unit.dx) * half;
      left.add(spine[i].$1 + normal);
      right.add(spine[i].$1 - normal);
    }
    final Path outline = Path()..moveTo(left.first.dx, left.first.dy);
    for (final Offset point in left.skip(1)) {
      outline.lineTo(point.dx, point.dy);
    }
    for (final Offset point in right.reversed) {
      outline.lineTo(point.dx, point.dy);
    }
    return outline..close();
  }
}

const double _directionReach = 0.5;
const double _ribbonHalfWidth = 1.35;
const double _ribbonTaper = 0.7;
const double _ribbonFloor = 0.12;
const double _shortestRibbon = 0.6;

Path _pathThrough(List<Offset> points) {
  final Path path = Path()..moveTo(points.first.dx, points.first.dy);
  for (final Offset point in points.skip(1)) {
    path.lineTo(point.dx, point.dy);
  }
  return path;
}

double polylineLength(List<Offset> points) {
  double length = 0;
  for (int i = 1; i < points.length; i++) {
    length += (points[i] - points[i - 1]).distance;
  }
  return length;
}

OpeningPolyline sampleOpeningPath(
  Path path, {
  double step = openingSampleStep,
}) {
  final List<Offset> points = <Offset>[];
  for (final PathMetric metric in path.computeMetrics()) {
    final int count = math.max(2, (metric.length / step).ceil());
    for (int i = 0; i <= count; i++) {
      final Tangent? tangent = metric.getTangentForOffset(
        metric.length * i / count,
      );
      if (tangent == null) {
        throw StateError('The path has no point at ${i / count} of a contour.');
      }
      points.add(tangent.position);
    }
  }
  if (points.isEmpty) {
    throw ArgumentError.value(path, 'path', 'has no contour to sample');
  }
  return OpeningPolyline(points);
}

OpeningPolyline openingArc(
  BloomDisc disc,
  double fromAngle,
  double toAngle, {
  double step = openingSampleStep,
}) {
  final int count = math.max(
    2,
    (disc.r * (toAngle - fromAngle).abs() / step).ceil(),
  );
  return OpeningPolyline(<Offset>[
    for (int i = 0; i <= count; i++)
      _onCircle(disc, fromAngle + (toAngle - fromAngle) * i / count),
  ]);
}

Offset _onCircle(BloomDisc disc, double angle) => Offset(
  disc.cx + disc.r * math.cos(angle),
  disc.cy + disc.r * math.sin(angle),
);

T _peonyPart<T extends BloomPart>(int index) {
  final BloomPart part = peonyPlantParts[index];
  if (part is T) {
    return part;
  }
  throw StateError('peonyPlantParts[$index] is ${part.runtimeType}, not $T.');
}

final BloomShape openingStemShape = _peonyPart<BloomShape>(0);
final BloomShape openingLeftLeafShape = _peonyPart<BloomShape>(1);
final BloomShape openingLeftVeinShape = _peonyPart<BloomShape>(2);
final BloomShape openingRightLeafShape = _peonyPart<BloomShape>(3);
final BloomShape openingRightVeinShape = _peonyPart<BloomShape>(4);
final List<BloomDisc> openingDiscs = List<BloomDisc>.unmodifiable(<BloomDisc>[
  for (int index = 5; index <= 10; index++) _peonyPart<BloomDisc>(index),
]);
final BloomShape openingCreaseShape = _peonyPart<BloomShape>(11);

final Color openingPetalInk = gardenPlantSpecFor(FlowerKind.peony).strokeColor;
final double openingPetalInkWidth = gardenPlantSpecFor(FlowerKind.peony)
    .strokeWidth;

final Path openingStemPath = bloomShapePath(openingStemShape);
final Path openingLeftLeafPath = bloomShapePath(openingLeftLeafShape);
final Path openingLeftVeinPath = bloomShapePath(openingLeftVeinShape);
final Path openingRightLeafPath = bloomShapePath(openingRightLeafShape);
final Path openingRightVeinPath = bloomShapePath(openingRightVeinShape);
final Path openingCreasePath = bloomShapePath(openingCreaseShape);

final Path openingMoundTopPath = Path()
  ..moveTo(7, 195)
  ..cubicTo(19, 181, 81, 181, 93, 195);

final Path openingMoundFillPath = Path()
  ..moveTo(7, 195)
  ..cubicTo(19, 181, 81, 181, 93, 195)
  ..close();

final List<Path> openingTuftPaths = List<Path>.unmodifiable(<Path>[
  _segment(const Offset(20, 187), const Offset(17, 180)),
  _segment(const Offset(24, 186), const Offset(25, 178)),
  _segment(const Offset(75, 186), const Offset(74, 178)),
  _segment(const Offset(79, 187), const Offset(83, 180)),
]);

Path _segment(Offset from, Offset to) => Path()
  ..moveTo(from.dx, from.dy)
  ..lineTo(to.dx, to.dy);

const List<Offset> openingLeafCentres = <Offset>[
  Offset(30, 153),
  Offset(70, 131),
];

List<Offset> openingCatmullRom(
  List<Offset> points,
  int perSegment, {
  Offset? after,
}) {
  if (points.length < 2 || perSegment < 1) {
    throw ArgumentError.value(
      points.length,
      'points',
      'needs at least two points and one sample a segment',
    );
  }
  final List<Offset> guide = <Offset>[...points, ?after];
  final int last = points.length - 1;
  final List<Offset> sampled = <Offset>[];
  for (int i = 0; i < last; i++) {
    final Offset p0 = guide[math.max(0, i - 1)];
    final Offset p1 = guide[i];
    final Offset p2 = guide[i + 1];
    final Offset p3 = guide[math.min(guide.length - 1, i + 2)];
    for (int k = 0; k < perSegment; k++) {
      final double t = k / perSegment;
      final double t2 = t * t;
      final double t3 = t2 * t;
      double axis(double a, double b, double c, double d) =>
          0.5 *
          (2 * b +
              (-a + c) * t +
              (2 * a - 5 * b + 4 * c - d) * t2 +
              (-a + 3 * b - 3 * c + d) * t3);
      sampled.add(
        Offset(
          axis(p0.dx, p1.dx, p2.dx, p3.dx),
          axis(p0.dy, p1.dy, p2.dy, p3.dy),
        ),
      );
    }
  }
  sampled.add(points[last]);
  return List<Offset>.unmodifiable(sampled);
}

List<Offset> openingJoin(List<List<Offset>> parts) =>
    List<Offset>.unmodifiable(<Offset>[
      for (int i = 0; i < parts.length; i++) ...parts[i].skip(i == 0 ? 0 : 1),
    ]);

final Offset openingGustHub = OpeningPose.of(
  openingFullBend,
  0,
).head(openingCoreCentre);

const int _entrySamples = 28;
const double _loopOuterRadius = 44;
const double _loopInnerRadius = 38;
const double openingGustLoopStretch = 1.06;
const int _loopSteps = 180;
const double _towardExit = 14;

const List<Offset> openingGustExitOffsets = <Offset>[
  Offset(0, -38),
  Offset(-2, 30),
  Offset(-6, 64),
];

final Offset _exitHeading =
    const Offset(0.3, -0.06) / const Offset(0.3, -0.06).distance;

final List<Offset> openingGustLoop = List<Offset>.unmodifiable(<Offset>[
  for (int k = 0; k <= _loopSteps; k++) _loopPoint(k / _loopSteps),
]);

Offset _loopPoint(double f) {
  final double angle = -math.pi / 2 + 2 * math.pi * f;
  final double radius =
      _loopOuterRadius + (_loopInnerRadius - _loopOuterRadius) * f;
  return Offset(
    openingGustHub.dx + openingGustLoopStretch * radius * math.cos(angle),
    openingGustHub.dy + radius * math.sin(angle),
  );
}

List<Offset> _entryToExit(List<Offset> from, Offset exitOffset) {
  final Offset end = openingGustHub + exitOffset;
  return openingCatmullRom(
    <Offset>[...from, end],
    _entrySamples,
    after: end + _exitHeading * _towardExit,
  );
}

final List<List<Offset>> openingGustEntries = List<List<Offset>>.unmodifiable(
  <List<Offset>>[
    openingCatmullRom(
      <Offset>[
        const Offset(-130, 66),
        const Offset(-72, 60),
        const Offset(-24, 49),
        Offset(openingGustHub.dx, openingGustHub.dy - _loopOuterRadius),
      ],
      _entrySamples,
      after: Offset(
        openingGustHub.dx + 30,
        openingGustHub.dy - _loopOuterRadius + 1,
      ),
    ),
    _entryToExit(const <Offset>[
      Offset(-155, 116),
      Offset(-84, 112),
      Offset(-18, 108),
    ], openingGustExitOffsets[1]),
    _entryToExit(const <Offset>[
      Offset(-120, 156),
      Offset(-52, 154),
      Offset(8, 150),
    ], openingGustExitOffsets[2]),
  ],
);

final List<List<Offset>> openingGustApproaches =
    List<List<Offset>>.unmodifiable(<List<Offset>>[
      openingJoin(<List<Offset>>[openingGustEntries[0], openingGustLoop]),
      openingGustEntries[1],
      openingGustEntries[2],
    ]);

class OpeningWashBlob {
  const OpeningWashBlob({
    required this.centre,
    required this.radius,
    required this.phase,
    this.verticalFactor = 1,
  });

  final Offset centre;
  final double radius;
  final double phase;
  final double verticalFactor;
}

Path openingWashBlobPath(OpeningWashBlob blob, double growth) {
  final Path path = Path();
  for (int k = 0; k <= 96; k++) {
    final double theta = 2 * math.pi * k / 96;
    final double reach =
        blob.radius *
        growth *
        (1 +
            0.08 * math.sin(3 * theta + blob.phase) +
            0.03 * math.sin(5 * theta + 2 * blob.phase));
    final Offset point = Offset(
      blob.centre.dx + reach * math.cos(theta),
      blob.centre.dy + reach * math.sin(theta) * blob.verticalFactor,
    );
    if (k == 0) {
      path.moveTo(point.dx, point.dy);
    } else {
      path.lineTo(point.dx, point.dy);
    }
  }
  return path..close();
}

final List<OpeningWashBlob> openingDiscWashBlobs =
    List<OpeningWashBlob>.unmodifiable(<OpeningWashBlob>[
      for (int i = 0; i < openingDiscs.length; i++)
        OpeningWashBlob(
          centre: Offset(openingDiscs[i].cx, openingDiscs[i].cy),
          radius: openingDiscs[i].r * 1.3,
          phase: 1.7 * i,
        ),
    ]);

const OpeningWashBlob openingLeftLeafWashBlob = OpeningWashBlob(
  centre: Offset(30, 153),
  radius: 30,
  phase: 0.4,
  verticalFactor: 0.6,
);

const OpeningWashBlob openingRightLeafWashBlob = OpeningWashBlob(
  centre: Offset(70, 131),
  radius: 30,
  phase: 2.2,
  verticalFactor: 0.6,
);

const OpeningWashBlob openingMoundWashBlob = OpeningWashBlob(
  centre: Offset(50, 191),
  radius: 52,
  phase: 1.1,
  verticalFactor: 0.3,
);
