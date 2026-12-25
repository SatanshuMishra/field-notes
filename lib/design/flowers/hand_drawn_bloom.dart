import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/domain/mood/flower_kind.dart';

import 'bloom_part.dart';
import 'bloom_part_painter.dart';
import 'bloom_shading.dart';
import 'flower_spec.dart';
import 'garden_plant_geometry.dart';
import 'garden_plant_spec.dart';

enum HandDrawnMarkKind { wash, pen }

final class HandDrawnMark {
  const HandDrawnMark({
    required this.path,
    required this.colour,
    required this.kind,
  });

  final Path path;
  final Color colour;
  final HandDrawnMarkKind kind;
}

const List<FlowerKind> handDrawnKindOrder = <FlowerKind>[
  FlowerKind.peony,
  FlowerKind.rose,
  FlowerKind.sunflower,
  FlowerKind.chrysanthemum,
  FlowerKind.daffodil,
  FlowerKind.lavender,
  FlowerKind.aster,
  FlowerKind.poppy,
  FlowerKind.bleedingHeart,
  FlowerKind.redSpiderLily,
];

const double handDrawnHeadViewBox = 44;

final Map<FlowerKind, List<HandDrawnMark>> _headMarks =
    <FlowerKind, List<HandDrawnMark>>{};

final Map<FlowerKind, List<HandDrawnMark>> _plantMarks =
    <FlowerKind, List<HandDrawnMark>>{};

int _orderIndexOf(FlowerKind kind) {
  final int index = handDrawnKindOrder.indexOf(kind);
  if (index < 0) {
    throw ArgumentError.value(
      kind,
      'kind',
      'is not a mood flower and keeps its procedural drawing',
    );
  }
  return index;
}

List<HandDrawnMark> handDrawnFlowerHead(FlowerKind kind) =>
    _headMarks.putIfAbsent(kind, () {
      final int index = _orderIndexOf(kind);
      final FlowerSpec spec = flowerSpecFor(kind);
      return List<HandDrawnMark>.unmodifiable(
        handDrawnBloom(
          shadedBloomHead(kind, spec.parts!),
          strokeColor: spec.strokeColor,
          strokeWidth: spec.strokeWidth,
          seed: index + 3,
        ),
      );
    });

List<HandDrawnMark> handDrawnPlant(FlowerKind kind) =>
    _plantMarks.putIfAbsent(kind, () {
      final int index = _orderIndexOf(kind);
      final GardenPlantSpec spec = gardenPlantSpecFor(kind);
      return List<HandDrawnMark>.unmodifiable(
        handDrawnBloom(
          shadedPlantParts(kind, spec.parts),
          strokeColor: spec.strokeColor,
          strokeWidth: spec.strokeWidth,
          seed: index + 20,
        ),
      );
    });

List<BloomPart> shadedPlantParts(FlowerKind kind, List<BloomPart> parts) {
  final List<BloomPart> head = gardenBloomHeadParts(kind);
  final int stem = parts.length - head.length;
  if (head.isEmpty || stem < 0) {
    return parts;
  }
  for (int i = 0; i < head.length; i++) {
    if (!identical(parts[stem + i], head[i])) {
      return parts;
    }
  }
  return List<BloomPart>.unmodifiable(<BloomPart>[
    ...parts.take(stem),
    ...shadedBloomHead(kind, head),
  ]);
}

List<HandDrawnMark> handDrawnBloom(
  List<BloomPart> parts, {
  required Color strokeColor,
  required double strokeWidth,
  required int seed,
  double amount = 1,
}) {
  final _HandDrawing drawing = _HandDrawing(seed: seed, amount: amount);
  for (final BloomPart part in parts) {
    drawing.drawPart(part, strokeColor: strokeColor, strokeWidth: strokeWidth);
  }
  return List<HandDrawnMark>.unmodifiable(drawing.marks);
}

class _HandDrawing {
  _HandDrawing({required this.seed, required this.amount})
    : _counter = seed,
      _lengthCoin = handDrawnRandom(seed * 31 + 5);

  final int seed;
  final double amount;
  final List<HandDrawnMark> marks = <HandDrawnMark>[];
  int _counter;
  final double Function() _lengthCoin;

  int _nextSeed() => ++_counter;

  void drawPart(
    BloomPart part, {
    required Color strokeColor,
    required double strokeWidth,
  }) {
    final double width = part.strokeWidth ?? strokeWidth;
    final Color ink = part.strokeColor ?? strokeColor;
    final Color? fill = part.fill;
    for (final _Outline outline in _outlinesOf(part)) {
      final List<Offset> points = outline.points;
      final Rect extent = _extentOf(points);
      final double size = extent.width + extent.height;
      final bool tiny = math.max(extent.width, extent.height) < 3.2;
      final double off = math.min(0.55, size * 0.035) * amount;
      if (fill != null && points.length > 2) {
        marks.add(
          HandDrawnMark(
            path: outline.closed
                ? handDrawnWash(
                    points,
                    seed: _nextSeed(),
                    rough: math.min(0.5, size * 0.025) * amount,
                    dx: tiny ? 0 : off * 0.9,
                    dy: tiny ? 0 : -off * 0.75,
                  )
                : handDrawnWash(
                    points,
                    seed: _nextSeed(),
                    rough: math.min(0.4, size * 0.02) * amount,
                    dx: off * 0.6,
                    dy: -off * 0.5,
                  ),
            colour: fill,
            kind: HandDrawnMarkKind.wash,
          ),
        );
      }
      if (!(width > 0) || (tiny && outline.closed)) {
        continue;
      }
      final double penWidth = math.max(0.35, width * 1.1);
      if (outline.closed) {
        _closedPens(points, ink, penWidth, size);
      } else {
        _openPen(part, points, ink, penWidth);
      }
    }
  }

  void _closedPens(
    List<Offset> points,
    Color ink,
    double penWidth,
    double size,
  ) {
    final int n = points.length;
    final int k0 = (handDrawnRandom(_nextSeed())() * n).floor();
    final int half = n ~/ 2 + 1;
    Offset around(int i) => points[((k0 + i) % n + n) % n];
    final List<Offset> first = <Offset>[
      for (int i = 0; i <= half; i++) around(i),
    ];
    final int secondLength = n - half + 2 + (_lengthCoin() < 0.5 ? 1 : 0);
    final List<Offset> second = <Offset>[
      for (int i = 0; i < secondLength; i++) around(half + i - 1),
    ];
    for (final List<Offset> stroke in <List<Offset>>[first, second]) {
      if (stroke.length > 1) {
        marks.add(
          HandDrawnMark(
            path: handDrawnPen(
              stroke,
              width: penWidth,
              seed: _nextSeed(),
              start: 0.62,
              end: 0.5,
              wobble: math.min(0.45, size * 0.02) * amount,
              ramp: math.min(6.0, size * 0.2),
              tail: math.min(8.0, size * 0.25),
            ),
            colour: ink,
            kind: HandDrawnMarkKind.pen,
          ),
        );
      }
    }
  }

  void _openPen(
    BloomPart part,
    List<Offset> points,
    Color ink,
    double penWidth,
  ) {
    final double length = (points.last - points.first).distance;
    final double defaultStart = part.strokeCap == StrokeCap.butt ? 0.95 : 0.7;
    final double start = switch (part) {
      BloomShape(:final double? penStart) => penStart ?? defaultStart,
      BloomDisc() || BloomOval() || BloomOvalRing() => defaultStart,
    };
    final double end = switch (part) {
      BloomShape(:final double? penEnd) => penEnd ?? 0.6,
      BloomDisc() || BloomOval() || BloomOvalRing() => 0.6,
    };
    marks.add(
      HandDrawnMark(
        path: handDrawnPen(
          points,
          width: penWidth,
          seed: _nextSeed(),
          start: start,
          end: end,
          wobble: math.min(0.4, length * 0.012) * amount,
          ramp: math.min(8.0, length * 0.2),
          tail: math.min(10.0, length * 0.25),
        ),
        colour: ink,
        kind: HandDrawnMarkKind.pen,
      ),
    );
  }

  List<double> _jitter(int index, double cx, double ry) {
    final double Function() r = handDrawnRandom(
      (seed * 977 + index * 131 + cx * 7 + ry * 13).round(),
    );
    final double a = (r() - 0.5) * 0.11 * amount;
    final double b = (r() - 0.5) * 0.1 * amount;
    final double c = (r() - 0.5) * 5 * amount;
    return <double>[a, b, c];
  }

  List<_Outline> _outlinesOf(BloomPart part) => switch (part) {
    BloomDisc() => <_Outline>[
      _Outline(
        _ovalPoints(part.cx, part.cy, part.r, part.r, _segmentsOf(part.r * 3)),
        closed: true,
      ),
    ],
    BloomOval() => <_Outline>[
      _jitteredOval(
        index: 0,
        cx: part.cx,
        cy: part.cy,
        rx: part.rx,
        ry: part.ry,
        degrees: part.rotationDeg,
        pivot: part.rotationDeg == 0
            ? Offset(part.cx, part.cy)
            : Offset(part.pivotX, part.pivotY),
      ),
    ],
    BloomOvalRing() => <_Outline>[
      for (int i = 0; i < part.count; i++)
        _jitteredOval(
          index: i,
          cx: part.cx,
          cy: part.cy,
          rx: part.rx,
          ry: part.ry,
          degrees: part.startDeg + part.stepDeg * i,
          pivot: Offset(part.pivotX, part.pivotY),
        ),
    ],
    BloomShape() => _shapeOutlines(part),
  };

  _Outline _jitteredOval({
    required int index,
    required double cx,
    required double cy,
    required double rx,
    required double ry,
    required double degrees,
    required Offset pivot,
  }) {
    final List<double> j = _jitter(index, cx, ry);
    final List<Offset> points = _ovalPoints(
      cx,
      cy,
      rx * (1 + j[0]),
      ry * (1 + j[1]),
      _segmentsOf((rx + ry) * 1.6),
    );
    return _Outline(_rotated(points, degrees + j[2], pivot), closed: true);
  }
}

final class _Outline {
  const _Outline(this.points, {required this.closed});

  final List<Offset> points;
  final bool closed;
}

int _segmentsOf(double n) => math.max(10, math.min(28, n.round()));

List<Offset> _ovalPoints(double cx, double cy, double rx, double ry, int n) =>
    <Offset>[
      for (int i = 0; i < n; i++)
        Offset(
          cx + math.cos(i / n * math.pi * 2 - math.pi / 2) * rx,
          cy + math.sin(i / n * math.pi * 2 - math.pi / 2) * ry,
        ),
    ];

List<Offset> _rotated(List<Offset> points, double degrees, Offset pivot) {
  if (degrees == 0) {
    return points;
  }
  final double a = degrees * math.pi / 180;
  final double c = math.cos(a);
  final double s = math.sin(a);
  return <Offset>[
    for (final Offset p in points)
      Offset(
        pivot.dx + (p.dx - pivot.dx) * c - (p.dy - pivot.dy) * s,
        pivot.dy + (p.dx - pivot.dx) * s + (p.dy - pivot.dy) * c,
      ),
  ];
}

const double _sampleStep = 1.6;

List<_Outline> _shapeOutlines(BloomShape shape) => <_Outline>[
  for (final PathMetric metric in bloomShapePath(shape).computeMetrics())
    if (metric.length > 0) _sampleContour(metric, closed: shape.close),
];

_Outline _sampleContour(PathMetric metric, {required bool closed}) {
  final int n = math.max(4, (metric.length / _sampleStep).ceil());
  final int count = closed ? n : n + 1;
  return _Outline(<Offset>[
    for (int i = 0; i < count; i++)
      metric.getTangentForOffset(metric.length * i / n)!.position,
  ], closed: closed);
}

Rect _extentOf(List<Offset> points) {
  double left = double.infinity;
  double top = double.infinity;
  double right = double.negativeInfinity;
  double bottom = double.negativeInfinity;
  for (final Offset p in points) {
    left = math.min(left, p.dx);
    top = math.min(top, p.dy);
    right = math.max(right, p.dx);
    bottom = math.max(bottom, p.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

const int _mask32 = 0xFFFFFFFF;

int _imul(int a, int b) => (a * b) & _mask32;

double Function() handDrawnRandom(int seed) {
  int state = seed & _mask32;
  return () {
    state = (state + 0x6D2B79F5) & _mask32;
    int t = state;
    t = _imul(t ^ (t >> 15), t | 1);
    t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & _mask32)) & _mask32;
    return ((t ^ (t >> 14)) & _mask32) / 4294967296;
  };
}

typedef _Noise = double Function(double s, double wavelength);

_Noise _noise(int seed) {
  final double Function() r = handDrawnRandom(seed);
  final List<(double, double)> waves = <(double, double)>[
    for (int i = 0; i < 4; i++) (r() * 6.283, 0.6 + r() * 0.8),
  ];
  return (double s, double wavelength) {
    double v = 0;
    for (final (double phase, double frequency) in waves) {
      v += math.sin(s / wavelength * 6.283 * frequency + phase);
    }
    return v / 2.6;
  };
}

List<Offset> _spline(
  List<Offset> points, {
  required bool closed,
  required double step,
}) {
  final int n = points.length;
  if (n == 2) {
    final Offset a = points[0];
    final Offset b = points[1];
    final int m = math.max(2, ((b - a).distance / step).ceil());
    return <Offset>[for (int i = 0; i <= m; i++) Offset.lerp(a, b, i / m)!];
  }
  Offset at(int i) => closed ? points[(i + n) % n] : points[i.clamp(0, n - 1)];
  final int last = closed ? n : n - 1;
  final List<Offset> out = <Offset>[];
  for (int i = 0; i < last; i++) {
    final Offset p0 = at(i - 1);
    final Offset p1 = at(i);
    final Offset p2 = at(i + 1);
    final Offset p3 = at(i + 2);
    final int m = math.max(2, ((p2 - p1).distance / step).ceil());
    final Offset m1 = (p2 - p0) * 0.5;
    final Offset m2 = (p3 - p1) * 0.5;
    for (int j = 0; j < m; j++) {
      final double t = j / m;
      final double t2 = t * t;
      final double t3 = t2 * t;
      out.add(
        p1 * (2 * t3 - 3 * t2 + 1) +
            m1 * (t3 - 2 * t2 + t) +
            p2 * (-2 * t3 + 3 * t2) +
            m2 * (t3 - t2),
      );
    }
  }
  if (!closed) {
    out.add(points[n - 1]);
  }
  return out;
}

Path _smoothClosed(List<Offset> points) {
  final Path path = Path();
  final int n = points.length;
  if (n < 3) {
    return path;
  }
  Offset mid(Offset a, Offset b) => (a + b) / 2;
  final Offset start = mid(points[n - 1], points[0]);
  path.moveTo(start.dx, start.dy);
  for (int i = 0; i < n; i++) {
    final Offset q = points[i];
    final Offset m = mid(q, points[(i + 1) % n]);
    path.quadraticBezierTo(q.dx, q.dy, m.dx, m.dy);
  }
  return path..close();
}

Offset _unitTangent(Offset a, Offset b) {
  final Offset d = b - a;
  final double l = d.distance;
  return l == 0 ? d : d / l;
}

const double _nib = -0.7;

Path handDrawnPen(
  List<Offset> points, {
  required double width,
  required int seed,
  required double start,
  required double end,
  required double wobble,
  required double ramp,
  required double tail,
}) {
  final List<Offset> line = _spline(points, closed: false, step: 1.6);
  final _Noise drift = _noise(seed * 97 + 3);
  final _Noise pressure = _noise(seed * 31 + 11);
  final _Noise tremor = _noise(seed * 53 + 29);
  final List<double> along = <double>[0];
  for (int i = 1; i < line.length; i++) {
    along.add(along.last + (line[i] - line[i - 1]).distance);
  }
  final double total = along.last;
  final List<Offset> left = <Offset>[];
  final List<Offset> right = <Offset>[];
  for (int i = 0; i < line.length; i++) {
    final Offset t = _unitTangent(
      line[math.max(0, i - 2)],
      line[math.min(line.length - 1, i + 2)],
    );
    final double s = along[i];
    final double shift = wobble * (drift(s, 52) * 0.8 + tremor(s, 13) * 0.16);
    final Offset q = Offset(
      line[i].dx - t.dy * shift,
      line[i].dy + t.dx * shift,
    );
    final double angle = math.atan2(t.dy, t.dx);
    double nibPressure = 0.74 + 0.36 * (math.sin(angle - _nib)).abs();
    nibPressure *= 1 + 0.2 * pressure(s, 34);
    final double rise = math.min(1.0, s / math.min(ramp, total / 3 + 0.01));
    final double fall = math.min(
      1.0,
      (total - s) / math.min(tail, total / 2.5 + 0.01),
    );
    nibPressure *=
        (start + (1 - start) * math.sin(rise * 1.5708)) *
        (end + (1 - end) * math.sin(fall * 1.5708));
    final double h = math.max(0.28, width * nibPressure / 2);
    left.add(Offset(q.dx - t.dy * h, q.dy + t.dx * h));
    right.add(Offset(q.dx + t.dy * h, q.dy - t.dx * h));
  }
  List<Offset> thinned(List<Offset> a) => <Offset>[
    for (int i = 0; i < a.length; i++)
      if (i.isEven || i == a.length - 1) a[i],
  ];
  return _smoothClosed(<Offset>[...thinned(left), ...thinned(right).reversed]);
}

Path handDrawnWash(
  List<Offset> points, {
  required int seed,
  required double rough,
  required double dx,
  required double dy,
}) {
  final List<Offset> ring = _spline(points, closed: true, step: 3.2);
  final _Noise broad = _noise(seed * 17 + 1);
  final _Noise fine = _noise(seed * 41 + 7);
  double s = 0;
  final List<Offset> edge = <Offset>[];
  for (int i = 0; i < ring.length; i++) {
    final Offset a = ring[(i - 1 + ring.length) % ring.length];
    final Offset b = ring[(i + 1) % ring.length];
    final double l = (b - a).distance;
    final Offset t = _unitTangent(a, b);
    s += l / 2;
    final double d = rough * (broad(s, 38) + 0.35 * fine(s, 9));
    edge.add(Offset(ring[i].dx - t.dy * d, ring[i].dy + t.dx * d));
  }
  final Offset drift =
      _extentOf(points).center + Offset(dx, dy) - _extentOf(edge).center;
  return _smoothClosed(<Offset>[for (final Offset p in edge) p + drift]);
}
