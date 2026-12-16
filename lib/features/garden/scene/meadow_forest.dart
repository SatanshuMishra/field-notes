import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_mountains.dart';
import 'package:field_notes/features/garden/scene/meadow_water.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';

const MeadowRgb meadowHaze = MeadowRgb(176, 196, 198);

const MeadowRgb _spruceBody = MeadowRgb(42, 76, 62);
const MeadowRgb _spruceLit = MeadowRgb(66, 104, 80);
const MeadowRgb _oldSpruceBody = MeadowRgb(38, 70, 58);
const MeadowRgb _oldSpruceLit = MeadowRgb(62, 100, 76);
const MeadowRgb _aspenDark = MeadowRgb(132, 160, 82);
const MeadowRgb _aspenLight = MeadowRgb(160, 184, 100);
const MeadowRgb _aspenBark = MeadowRgb(222, 218, 204);
const Color _spruceTrunk = Color(0xFF4A3A2C);
const Color _spruceInk = Color(0xFF253D33);
const Color _aspenInk = Color(0xFF3D5A2E);
const Color _hiveCord = Color(0xFF3F3024);
const Color _hiveFill = Color(0xFFC9A15A);
const Color _hiveInk = Color(0xFF6B4A24);
const Color _spruceShadow = Color(0xFF1E2C1E);

const int _attempts = 210;
const int _shoreAttempts = 26;
const double _streamClearance = 0.14;
const double _inkDepth = 4.4;
const double _nightMargin = 1;
const double _nightMitre = 2.5;
const int _nightArcSteps = 24;
const double _nightTiny = 1e-9;

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _worldX(double x, double z) =>
    (x - meadowWorldWidth / 2) * z / meadowSpread;

double _hazeOf(double z) => ((z - 2.2) / 8).clamp(0.0, 1.0) * 0.55;

class MeadowWings {
  const MeadowWings({
    required this.leftNear,
    required this.leftFar,
    required this.rightNear,
    required this.rightFar,
    required this.phase,
  });

  final double leftNear;
  final double leftFar;
  final double rightNear;
  final double rightFar;
  final double phase;

  double innerAt(int side, double z) {
    final double t = ((z - 2.3) / 6.5).clamp(0.0, 1.0);
    final double near = side < 0 ? leftNear : rightNear;
    final double far = side < 0 ? leftFar : rightFar;
    return _lerp(near, far, math.sqrt(t)) +
        (side < 0 ? 1 : -1) * 18 * math.sin(z * 2.3 + phase);
  }
}

class MeadowTree {
  const MeadowTree({
    required this.x,
    required this.y,
    required this.worldX,
    required this.depth,
    required this.height,
    required this.aspen,
    required this.side,
    required this.art,
  });

  final double x;
  final double y;
  final double worldX;
  final double depth;
  final double height;
  final bool aspen;
  final int side;
  final List<MeadowShape> art;

  double get top => y - height;
}

class MeadowOldSpruce {
  const MeadowOldSpruce({
    required this.x,
    required this.y,
    required this.depth,
    required this.height,
    required this.width,
    required this.side,
    required this.day,
    required this.hive,
    required this.centre,
    required this.artAtOrigin,
    required this.frameAtOrigin,
    required this.outlineAtOrigin,
  });

  final double x;
  final double y;
  final double depth;
  final double height;
  final double width;
  final int side;
  final int day;
  final Offset hive;
  final Offset centre;
  final List<MeadowShape> artAtOrigin;
  final Rect frameAtOrigin;
  final List<Offset> outlineAtOrigin;

  double get top => y - height;

  List<Offset> get clip => List<Offset>.unmodifiable(<Offset>[
    for (final Offset point in outlineAtOrigin)
      Offset(x + point.dx, y + point.dy),
  ]);

  bool displaces(double treeX, double treeY) =>
      (treeX - x).abs() < width * 0.55 && treeY > y - 30 && treeY < y + 24;
}

class MeadowForest {
  const MeadowForest({
    required this.wings,
    required this.trees,
    required this.oldSpruce,
  });

  static MeadowForest build(
    MeadowRandom random, {
    required MeadowWater water,
    required MeadowMountains mountains,
    required MeadowYear year,
  }) {
    final double leftNear = random.between(190, 320);
    final double leftFar = random.between(380, 500);
    final double rightNear = meadowWorldWidth - random.between(190, 320);
    final double rightFar = meadowWorldWidth - random.between(380, 500);
    final bool widenLeft = random.next() < 0.5;
    final double widenNear = random.between(50, 110);
    final double widenFar = random.between(60, 140);
    final MeadowWings wings = MeadowWings(
      leftNear: widenLeft ? leftNear - widenNear : leftNear,
      leftFar: widenLeft ? leftFar - widenFar : leftFar,
      rightNear: widenLeft ? rightNear : rightNear + widenNear,
      rightFar: widenLeft ? rightFar : rightFar + widenFar,
      phase: mountains.skirtPhases[0],
    );

    final List<_Stand> stands = <_Stand>[];
    for (int i = 0; i < _attempts; i++) {
      final int side = random.next() < 0.5 ? -1 : 1;
      final double z = 1 / random.between(1 / 9.5, 1 / 2.3);
      final double inner = wings.innerAt(side, z);
      final double u = math.pow(random.next(), 0.75).toDouble();
      final double x = side < 0
          ? -40 + (inner + 40) * u
          : meadowWorldWidth + 40 - (meadowWorldWidth + 40 - inner) * u;
      final double worldX = _worldX(x, z);
      if (water.inLake(worldX, z) ||
          water.inStream(worldX, z, _streamClearance)) {
        continue;
      }
      final MeadowPoint q = meadowProject(worldX, z);
      final double height =
          random.between(0.42, 0.82) *
          meadowSpread /
          z *
          (random.next() < 0.25 ? 0.6 : 1);
      stands.add(
        _Stand(
          x: q.x,
          y: q.y,
          worldX: worldX,
          depth: z,
          height: height,
          aspen: random.next() < 0.07,
          side: side,
        ),
      );
    }
    for (int i = 0; i < _shoreAttempts; i++) {
      final double angle = random.next() * math.pi * 2;
      final double worldX =
          water.lakeCentreX + water.lakeRadiusX * math.cos(angle) * 1.06;
      final double z =
          water.lakeCentreDepth +
          water.lakeRadiusDepth * math.sin(angle) * 1.06;
      if (z < meadowMouthDepth + 0.6 ||
          (worldX - water.streamCentre(z)).abs() < 0.4) {
        continue;
      }
      final MeadowPoint q = meadowProject(worldX, z);
      final double height = random.between(0.3, 0.6) * meadowSpread / z;
      stands.add(
        _Stand(
          x: q.x,
          y: q.y,
          worldX: worldX,
          depth: z,
          height: height,
          aspen: random.next() < 0.2,
          side: worldX < 0 ? -1 : 1,
        ),
      );
    }

    final MeadowOldSpruce? oldSpruce = year.hasSpruce
        ? _oldSpruce(random, water: water, wings: wings, year: year)
        : null;
    final List<_Stand> kept = <_Stand>[
      for (final _Stand stand in stands)
        if (oldSpruce == null || !oldSpruce.displaces(stand.x, stand.y)) stand,
    ];
    final List<int> order = List<int>.generate(kept.length, (int i) => i)
      ..sort((int a, int b) {
        final int byRow = kept[a].y.compareTo(kept[b].y);
        return byRow != 0 ? byRow : a.compareTo(b);
      });
    final List<MeadowTree> trees = <MeadowTree>[
      for (final int index in order) kept[index].grow(random),
    ];
    return MeadowForest(
      wings: wings,
      trees: List<MeadowTree>.unmodifiable(trees),
      oldSpruce: oldSpruce,
    );
  }

  final MeadowWings wings;
  final List<MeadowTree> trees;
  final MeadowOldSpruce? oldSpruce;

  double innerAt(int side, double z) => wings.innerAt(side, z);
}

class _Stand {
  const _Stand({
    required this.x,
    required this.y,
    required this.worldX,
    required this.depth,
    required this.height,
    required this.aspen,
    required this.side,
  });

  final double x;
  final double y;
  final double worldX;
  final double depth;
  final double height;
  final bool aspen;
  final int side;

  MeadowTree grow(MeadowRandom random) => MeadowTree(
    x: x,
    y: y,
    worldX: worldX,
    depth: depth,
    height: height,
    aspen: aspen,
    side: side,
    art: aspen
        ? _aspenArt(random, x, y, height, depth)
        : _spruceArt(random, x, y, height, depth),
  );
}

MeadowOldSpruce _oldSpruce(
  MeadowRandom random, {
  required MeadowWater water,
  required MeadowWings wings,
  required MeadowYear year,
}) {
  final MeadowRun run = year.longestRun;
  final double middle = (run.first + run.last) / 2 / (year.daysInYear - 1);
  final double z = meadowDepthOf(middle).clamp(2.4, 4.2);
  final int side = water.streamCentre(z) > 0 ? -1 : 1;
  final double x =
      wings.innerAt(side, z) +
      (side < 0 ? random.between(-20, 20) : -random.between(-20, 20));
  final MeadowPoint q = meadowProject(_worldX(x, z), z);
  final double height = math.min(390, 1.05 * meadowSpread / z);
  final double width = height * 0.34;
  final _SpruceDrawing drawing = _spruceDrawing(
    random,
    0,
    0,
    height,
    math.min(z, 4),
    body: _oldSpruceBody,
    lit: _oldSpruceLit,
  );
  final Offset hive = Offset(-side * width * 0.18, -height * 0.3);
  final MeadowEllipse comb = MeadowEllipse(
    centre: hive,
    radiusX: height * 0.018,
    radiusY: height * 0.024,
  );
  final MeadowEllipse shadow = MeadowEllipse(
    centre: const Offset(0, 2),
    radiusX: width * 0.62,
    radiusY: height * 0.02,
  );
  final Offset cordTop = hive + Offset(0, -height * 0.03);
  return MeadowOldSpruce(
    x: q.x,
    y: q.y,
    depth: z,
    height: height,
    width: width,
    side: side,
    day: run.last,
    hive: Offset(q.x + hive.dx, q.y + hive.dy),
    centre: Offset(q.x, q.y - height * 0.5),
    artAtOrigin: List<MeadowShape>.unmodifiable(<MeadowShape>[
      MeadowShape.fill(shadow, colour: _spruceShadow, opacity: 0.25),
      ...drawing.art,
      MeadowShape.stroke(
        MeadowOutline.polyline(<Offset>[
          cordTop,
          hive + Offset(0, -height * 0.01),
        ]),
        colour: _hiveCord,
        width: height * 0.004,
      ),
      MeadowShape.fill(comb, colour: _hiveFill),
      MeadowShape.stroke(comb, colour: _hiveInk, width: height * 0.0035),
      MeadowShape.stroke(
        MeadowOutline(
          List<MeadowSegment>.unmodifiable(<MeadowSegment>[
            MeadowSegment.move(hive + Offset(-height * 0.016, -height * 0.006)),
            MeadowSegment.line(hive + Offset(height * 0.016, -height * 0.006)),
            MeadowSegment.move(hive + Offset(-height * 0.017, height * 0.008)),
            MeadowSegment.line(hive + Offset(height * 0.017, height * 0.008)),
          ]),
        ),
        colour: _hiveInk,
        width: height * 0.003,
      ),
    ]),
    frameAtOrigin: Rect.fromLTWH(
      -width * 0.7,
      -height - 4,
      width * 1.4,
      height + 10,
    ),
    outlineAtOrigin: _nightOutline(
      drawing,
      shadow: shadow,
      hive: _convexHull(<Offset>[..._ovalRing(comb), cordTop]),
    ),
  );
}

typedef _SpruceDrawing = ({
  List<MeadowShape> art,
  Offset top,
  List<Offset> right,
  List<Offset> left,
});

List<MeadowShape> _spruceArt(
  MeadowRandom random,
  double x,
  double y,
  double height,
  double z,
) => _spruceDrawing(random, x, y, height, z).art;

_SpruceDrawing _spruceDrawing(
  MeadowRandom random,
  double x,
  double y,
  double height,
  double z, {
  MeadowRgb body = _spruceBody,
  MeadowRgb lit = _spruceLit,
}) {
  final double haze = _hazeOf(z);
  final int levels = 7 + (random.next() * 4).floor();
  final double w = height * random.between(0.28, 0.36);
  final double trunk = height * 0.07;
  final double step = (height - trunk) / levels;
  final List<Offset> left = <Offset>[];
  final List<Offset> right = <Offset>[];
  for (int i = 1; i <= levels; i++) {
    final double t = i / levels;
    final double row = y - trunk - (height - trunk) * (1 - t);
    final double half =
        w / 2 * math.pow(t, 0.85) * (1 + random.between(-0.1, 0.1));
    final double inner = half * 0.58;
    left.add(Offset(x - half, row));
    right.add(Offset(x + half * (1 + random.between(-0.08, 0.08)), row));
    if (i < levels) {
      left.add(Offset(x - inner, row - step * 0.32));
      right.add(Offset(x + inner, row - step * 0.32));
    }
  }
  final Offset top = Offset(x, y - height);
  final MeadowOutline crown = MeadowOutline.polygon(<Offset>[
    top,
    ...right,
    ...left.reversed,
  ]);
  final List<MeadowShape> art = List<MeadowShape>.unmodifiable(<MeadowShape>[
    MeadowShape.stroke(
      MeadowOutline.polyline(<Offset>[
        Offset(x, y),
        Offset(x, y - trunk * 1.6),
      ]),
      colour: _spruceTrunk,
      width: math.max(0.8, height * 0.028),
    ),
    MeadowShape.fill(crown, colour: body.mix(meadowHaze, haze).toColour()),
    if (z < _inkDepth)
      MeadowShape.stroke(
        crown,
        colour: _spruceInk,
        width: math.max(0.5, height * 0.005),
        rounded: true,
      ),
    MeadowShape.fill(
      MeadowOutline.polygon(<Offset>[top, ...left, Offset(x, y - trunk)]),
      colour: lit.mix(meadowHaze, haze).toColour(),
      opacity: 0.55,
    ),
  ]);
  return (
    art: art,
    top: top,
    right: List<Offset>.unmodifiable(right),
    left: List<Offset>.unmodifiable(left),
  );
}

List<MeadowShape> _aspenArt(
  MeadowRandom random,
  double x,
  double y,
  double height,
  double z,
) {
  final double haze = _hazeOf(z);
  final Color dark = _aspenDark.mix(meadowHaze, haze).toColour();
  final Color light = _aspenLight.mix(meadowHaze, haze).toColour();
  final List<MeadowShape> shapes = <MeadowShape>[
    MeadowShape.stroke(
      MeadowOutline.polyline(<Offset>[
        Offset(x, y),
        Offset(x + height * 0.02, y - height * 0.72),
      ]),
      colour: _aspenBark.mix(meadowHaze, haze).toColour(),
      width: math.max(0.8, height * 0.035),
      rounded: true,
    ),
  ];
  for (int i = 0; i < 7; i++) {
    final double cx = x + random.between(-0.1, 0.1) * height;
    final double cy = y - height * random.between(0.45, 0.92);
    final double rx = height * random.between(0.06, 0.1);
    final MeadowEllipse crown = MeadowEllipse(
      centre: Offset(cx, cy),
      radiusX: rx,
      radiusY: rx * 1.25,
    );
    shapes.add(MeadowShape.fill(crown, colour: i.isOdd ? dark : light));
    if (z < _inkDepth) {
      shapes.add(
        MeadowShape.stroke(
          crown,
          colour: _aspenInk,
          width: math.max(0.5, height * 0.004),
        ),
      );
    }
  }
  return List<MeadowShape>.unmodifiable(shapes);
}

List<Offset> _ovalArc(MeadowEllipse oval, double from, double to, int steps) =>
    <Offset>[
      for (int i = 0; i <= steps; i++)
        oval.centre +
            Offset(
              oval.radiusX * math.cos(from + (to - from) * i / steps),
              oval.radiusY * math.sin(from + (to - from) * i / steps),
            ),
    ];

List<Offset> _ovalRing(MeadowEllipse oval) =>
    _ovalArc(oval, 0, math.pi * 2, _nightArcSteps).sublist(1);

double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

double _signedArea(List<Offset> points) {
  double sum = 0;
  for (int i = 0; i < points.length; i++) {
    sum += _cross(points[i], points[(i + 1) % points.length]);
  }
  return sum / 2;
}

List<Offset> _clockwise(List<Offset> points) =>
    _signedArea(points) < 0 ? points.reversed.toList() : points;

List<Offset> _convexHull(List<Offset> points) {
  final List<Offset> sorted = <Offset>[...points]
    ..sort((Offset a, Offset b) {
      final int byX = a.dx.compareTo(b.dx);
      return byX != 0 ? byX : a.dy.compareTo(b.dy);
    });
  List<Offset> chain(Iterable<Offset> ordered) {
    final List<Offset> kept = <Offset>[];
    for (final Offset p in ordered) {
      while (kept.length >= 2 &&
          _cross(kept.last - kept[kept.length - 2], p - kept.last) <= 0) {
        kept.removeLast();
      }
      kept.add(p);
    }
    return kept..removeLast();
  }

  return _clockwise(<Offset>[...chain(sorted), ...chain(sorted.reversed)]);
}

List<Offset> _nightOutline(
  _SpruceDrawing drawing, {
  required MeadowEllipse shadow,
  required List<Offset> hive,
}) {
  final List<Offset> body = _clockwise(<Offset>[
    drawing.top,
    ...drawing.right,
    ..._ovalArc(shadow, 0, math.pi, _nightArcSteps),
    ...drawing.left.reversed,
  ]);
  return List<Offset>.unmodifiable(
    _outset(_merged(body, _clockwise(hive)), _nightMargin),
  );
}

bool _insideConvex(List<Offset> polygon, Offset point) {
  for (int j = 0; j < polygon.length; j++) {
    final Offset from = polygon[j];
    final Offset to = polygon[(j + 1) % polygon.length];
    if (_cross(to - from, point - from) <= 0) {
      return false;
    }
  }
  return true;
}

final class _Crossing {
  const _Crossing({
    required this.bodyEdge,
    required this.bodyAt,
    required this.hiveEdge,
    required this.hiveAt,
    required this.point,
    required this.entering,
  });

  final int bodyEdge;
  final double bodyAt;
  final int hiveEdge;
  final double hiveAt;
  final Offset point;
  final bool entering;
}

List<_Crossing> _crossings(List<Offset> body, List<Offset> hive) {
  final List<_Crossing> found = <_Crossing>[];
  for (int i = 0; i < body.length; i++) {
    final Offset a = body[i];
    final Offset along = body[(i + 1) % body.length] - a;
    for (int j = 0; j < hive.length; j++) {
      final Offset c = hive[j];
      final Offset side = hive[(j + 1) % hive.length] - c;
      final double denominator = _cross(along, side);
      if (denominator.abs() < _nightTiny) {
        continue;
      }
      final double t = _cross(c - a, side) / denominator;
      final double u = _cross(c - a, along) / denominator;
      if (t >= 0 && t < 1 && u >= 0 && u < 1) {
        found.add(
          _Crossing(
            bodyEdge: i,
            bodyAt: t,
            hiveEdge: j,
            hiveAt: u,
            point: a + along * t,
            entering: _cross(side, along) > 0,
          ),
        );
      }
    }
  }
  return found;
}

_Crossing? _nextCrossing(
  Iterable<_Crossing> crossings,
  bool Function(_Crossing crossing) onEdge,
  double Function(_Crossing crossing) at,
  double after,
) {
  _Crossing? best;
  for (final _Crossing crossing in crossings) {
    if (onEdge(crossing) &&
        at(crossing) > after &&
        (best == null || at(crossing) < at(best))) {
      best = crossing;
    }
  }
  return best;
}

List<Offset> _merged(List<Offset> body, List<Offset> hive) {
  final List<_Crossing> crossings = _crossings(body, hive);
  if (crossings.isEmpty) {
    return body;
  }
  final int start = body.indexWhere(
    (Offset point) => !_insideConvex(hive, point),
  );
  if (start < 0) {
    throw StateError('the spruce body lies wholly inside its hive');
  }
  final List<Offset> traced = <Offset>[body[start]];
  final int limit = (body.length + hive.length + crossings.length) * 4;
  bool onBody = true;
  int edge = start;
  double at = 0;
  for (int step = 0; step < limit; step++) {
    if (onBody) {
      final int current = edge;
      final _Crossing? next = _nextCrossing(
        crossings,
        (_Crossing c) => c.bodyEdge == current && c.entering,
        (_Crossing c) => c.bodyAt,
        at,
      );
      if (next != null) {
        traced.add(next.point);
        onBody = false;
        edge = next.hiveEdge;
        at = next.hiveAt;
        continue;
      }
      edge = (edge + 1) % body.length;
      at = 0;
      if (edge == start) {
        return traced;
      }
      traced.add(body[edge]);
    } else {
      final int current = edge;
      final _Crossing? next = _nextCrossing(
        crossings,
        (_Crossing c) => c.hiveEdge == current,
        (_Crossing c) => c.hiveAt,
        at,
      );
      if (next != null) {
        traced.add(next.point);
        onBody = true;
        edge = next.bodyEdge;
        at = next.bodyAt;
        continue;
      }
      edge = (edge + 1) % hive.length;
      at = 0;
      traced.add(hive[edge]);
    }
  }
  throw StateError('the spruce night outline did not close');
}

List<Offset> _outset(List<Offset> polygon, double margin) {
  final List<Offset> points = <Offset>[
    for (int i = 0; i < polygon.length; i++)
      if ((polygon[i] - polygon[(i + 1) % polygon.length]).distance >
          _nightTiny)
        polygon[i],
  ];
  Offset outward(Offset from, Offset to) {
    final Offset d = to - from;
    return Offset(d.dy, -d.dx) / d.distance;
  }

  return <Offset>[
    for (int i = 0; i < points.length; i++)
      points[i] +
          _mitre(
            outward(points[(i - 1 + points.length) % points.length], points[i]),
            outward(points[i], points[(i + 1) % points.length]),
            margin,
          ),
  ];
}

Offset _mitre(Offset before, Offset after, double margin) {
  final Offset sum = before + after;
  final double bend = 1 + before.dx * after.dx + before.dy * after.dy;
  if (sum.distance < _nightTiny) {
    return before * margin;
  }
  final double reach = math.min(_nightMitre, math.sqrt(2 / bend)) * margin;
  return sum / sum.distance * reach;
}
