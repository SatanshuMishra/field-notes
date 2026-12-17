import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/bloom_part_painter.dart';
import 'package:field_notes/design/flowers/bloom_shading.dart';
import 'package:field_notes/design/flowers/flower_palette.dart';
import 'package:field_notes/design/flowers/flower_spec.dart';
import 'package:field_notes/design/flowers/garden_plant_geometry.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:flutter_test/flutter_test.dart';

const List<FlowerKind> _shaded = <FlowerKind>[
  FlowerKind.rose,
  FlowerKind.peony,
  FlowerKind.poppy,
  FlowerKind.daffodil,
];

const Color _daffodilCorona = Color(0xFFF6C35E);

typedef _Head = ({String name, FlowerKind kind, List<BloomPart> parts});

List<_Head> _headsOf(FlowerKind kind) => <_Head>[
  (name: '${kind.name} icon', kind: kind, parts: flowerSpecFor(kind).parts!),
  (name: '${kind.name} planted', kind: kind, parts: gardenBloomHeadParts(kind)),
];

Rect _ovalBounds(
  double cx,
  double cy,
  double rx,
  double ry,
  double degrees,
  double pivotX,
  double pivotY,
) {
  final double a = degrees * math.pi / 180;
  final Float64List rotation = Float64List.fromList(<double>[
    math.cos(a), math.sin(a), 0, 0, //
    -math.sin(a), math.cos(a), 0, 0, //
    0, 0, 1, 0, //
    pivotX - pivotX * math.cos(a) + pivotY * math.sin(a),
    pivotY - pivotX * math.sin(a) - pivotY * math.cos(a), 0, 1,
  ]);
  return (Path()..addOval(
        Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
      ))
      .transform(rotation)
      .getBounds();
}

Rect _partBounds(BloomPart part) => switch (part) {
  BloomDisc() => Rect.fromCircle(
    center: Offset(part.cx, part.cy),
    radius: part.r,
  ),
  BloomOval() => _ovalBounds(
    part.cx,
    part.cy,
    part.rx,
    part.ry,
    part.rotationDeg,
    part.pivotX,
    part.pivotY,
  ),
  BloomOvalRing() => <Rect>[
    for (int i = 0; i < part.count; i++)
      _ovalBounds(
        part.cx,
        part.cy,
        part.rx,
        part.ry,
        part.startDeg + part.stepDeg * i,
        part.pivotX,
        part.pivotY,
      ),
  ].reduce((Rect a, Rect b) => a.expandToInclude(b)),
  BloomShape() => _shapeBounds(part),
};

Rect _shapeBounds(BloomShape shape) {
  Rect? bounds;
  for (final PathMetric metric in bloomShapePath(shape).computeMetrics()) {
    final int n = math.max(8, (metric.length * 4).ceil());
    for (int i = 0; i <= n; i++) {
      final Offset at = metric
          .getTangentForOffset(metric.length * i / n)!
          .position;
      final Rect dot = Rect.fromLTWH(at.dx, at.dy, 0, 0);
      bounds = bounds == null ? dot : bounds.expandToInclude(dot);
    }
  }
  return bounds!;
}

Rect _unionOf(Iterable<BloomPart> parts) =>
    parts.map(_partBounds).reduce((Rect a, Rect b) => a.expandToInclude(b));

bool _within(Rect inner, Rect outer, double slack) =>
    inner.left >= outer.left - slack &&
    inner.top >= outer.top - slack &&
    inner.right <= outer.right + slack &&
    inner.bottom <= outer.bottom + slack;

double _strokeOf(BloomPart part, FlowerKind kind) =>
    part.strokeWidth ?? flowerSpecFor(kind).strokeWidth;

bool _isNew(BloomPart part, List<BloomPart> input) =>
    !input.any((BloomPart original) => identical(original, part));

bool _reEmittedDaffodil(BloomPart part) =>
    part is BloomOvalRing ||
    (part is BloomDisc &&
        (part.fill == _daffodilCorona ||
            part.fill == FlowerColors.daffodilCorona2 ||
            part.fill == FlowerColors.daffodilCorona3));

Set<Color> _addedColours(_Head head) {
  final List<BloomPart> out = shadedBloomHead(head.kind, head.parts);
  return <Color>{
    for (final BloomPart part in out)
      if (_isNew(part, head.parts)) ...<Color>[?part.fill, ?part.strokeColor],
  };
}

List<double> _ringAngles(BloomOvalRing ring) => <double>[
  for (int i = 0; i < ring.count; i++) (ring.startDeg + ring.stepDeg * i) % 360,
];

void main() {
  test('the six other flowers come back unchanged', () {
    for (final FlowerKind kind in <FlowerKind>[
      FlowerKind.sunflower,
      FlowerKind.chrysanthemum,
      FlowerKind.lavender,
      FlowerKind.aster,
      FlowerKind.bleedingHeart,
      FlowerKind.redSpiderLily,
    ]) {
      final List<BloomPart> parts = flowerSpecFor(kind).parts!;
      final List<BloomPart> shaded = shadedBloomHead(kind, parts);
      expect(shaded, hasLength(parts.length), reason: kind.name);
      for (int i = 0; i < parts.length; i++) {
        expect(shaded[i], same(parts[i]), reason: '${kind.name} part $i');
      }
    }
  });

  test('every added tone is a fill with no stroke inside the flower', () {
    for (final FlowerKind kind in _shaded) {
      for (final _Head head in _headsOf(kind)) {
        final List<BloomPart> out = shadedBloomHead(kind, head.parts);
        final Rect flower = _unionOf(head.parts);
        final List<BloomPart> added = <BloomPart>[
          for (final BloomPart part in out)
            if (_isNew(part, head.parts) &&
                !(kind == FlowerKind.daffodil && _reEmittedDaffodil(part)))
              part,
        ];
        expect(added, isNotEmpty, reason: head.name);
        for (final BloomPart part in added) {
          final double stroke = _strokeOf(part, kind);
          final bool tone =
              part is BloomDisc || (part is BloomShape && part.close);
          if (tone) {
            expect(part.fill, isNotNull, reason: '${head.name} tone fill');
            expect(stroke, 0, reason: '${head.name} tone stroke');
          } else {
            expect(part.fill, isNull, reason: '${head.name} crease fill');
            expect(stroke, lessThan(1.2), reason: '${head.name} crease');
            expect(stroke, greaterThan(0), reason: '${head.name} crease');
          }
        }
        for (final BloomPart part in out) {
          expect(
            _within(_partBounds(part), flower, 0.5),
            isTrue,
            reason:
                '${head.name}: ${_partBounds(part)} leaves the flower $flower',
          );
        }
      }
    }
  });

  test('the outlines keep their places, colours and widths', () {
    for (final FlowerKind kind in _shaded) {
      for (final _Head head in _headsOf(kind)) {
        final List<BloomPart> out = shadedBloomHead(kind, head.parts);
        final List<BloomPart> stroked = <BloomPart>[
          for (final BloomPart part in head.parts)
            if (_strokeOf(part, kind) > 0) part,
        ];
        expect(stroked, isNotEmpty, reason: head.name);
        for (final BloomPart part in stroked) {
          if (kind == FlowerKind.daffodil && _reEmittedDaffodilInput(part)) {
            continue;
          }
          expect(
            out.any((BloomPart kept) => identical(kept, part)),
            isTrue,
            reason: '${head.name} keeps its outline',
          );
        }
        if (kind == FlowerKind.daffodil) {
          _expectDaffodilReEmitted(head, out);
        }
        final Rect before = _unionOf(head.parts);
        final Rect after = _unionOf(out);
        for (final (double a, double b) in <(double, double)>[
          (before.left, after.left),
          (before.top, after.top),
          (before.right, after.right),
          (before.bottom, after.bottom),
        ]) {
          expect(b, closeTo(a, 0.5), reason: '${head.name} keeps its size');
        }
      }
    }
  });

  test('each shaded kind adds the approved tones', () {
    final Map<FlowerKind, List<Color>> approved = <FlowerKind, List<Color>>{
      FlowerKind.rose: const <Color>[
        Color(0xFFC95B69),
        Color(0xFFB94C5B),
        Color(0xFFE88993),
      ],
      FlowerKind.peony: const <Color>[
        Color(0xFFE6909F),
        Color(0xFFDD8294),
        Color(0xFFFAC9CF),
        Color(0xFFF6B9C2),
        Color(0xFFC95F72),
        Color(0xFFD2667A),
        Color(0xFFEE98A6),
      ],
      FlowerKind.poppy: const <Color>[
        Color(0xFFB8392D),
        Color(0xFFC9443A),
        Color(0xFFBD3D31),
        Color(0xFFEE7769),
        Color(0xFF9C3328),
        Color(0xFF7E8458),
      ],
      FlowerKind.daffodil: const <Color>[
        Color(0xFFEDD06E),
        Color(0xFFD8B84A),
        Color(0xFFF6C35E),
        Color(0xFFF0A838),
        Color(0xFFC9821F),
        Color(0xFFCB7A17),
      ],
    };
    for (final FlowerKind kind in _shaded) {
      final Set<Color> added = <Color>{
        for (final _Head head in _headsOf(kind)) ..._addedColours(head),
      };
      expect(added, containsAll(approved[kind]!), reason: kind.name);
    }
    for (final _Head head in _headsOf(FlowerKind.poppy)) {
      final BloomPart pod = shadedBloomHead(head.kind, head.parts).last;
      expect(pod, isA<BloomDisc>(), reason: head.name);
      expect(pod.fill, const Color(0xFF7E8458), reason: head.name);
    }
  });
}

bool _reEmittedDaffodilInput(BloomPart part) =>
    part is BloomOvalRing ||
    (part is BloomDisc &&
        (part.fill == FlowerColors.daffodilCorona1 ||
            part.fill == FlowerColors.daffodilCorona2 ||
            part.fill == FlowerColors.daffodilCorona3));

void _expectDaffodilReEmitted(_Head head, List<BloomPart> out) {
  final BloomOvalRing ring = head.parts.whereType<BloomOvalRing>().single;
  final List<BloomOvalRing> rings = out.whereType<BloomOvalRing>().toList();
  expect(rings, hasLength(2), reason: '${head.name} splits its petals');
  expect(
    <double>[for (final BloomOvalRing half in rings) ..._ringAngles(half)]
      ..sort(),
    _ringAngles(ring)..sort(),
    reason: '${head.name} keeps every petal',
  );
  for (final BloomOvalRing half in rings) {
    expect(
      (half.cx, half.cy, half.rx, half.ry, half.pivotX, half.pivotY),
      (ring.cx, ring.cy, ring.rx, ring.ry, ring.pivotX, ring.pivotY),
      reason: '${head.name} petal places',
    );
    expect(half.strokeColor, ring.strokeColor, reason: head.name);
    expect(half.strokeWidth, ring.strokeWidth, reason: head.name);
  }
  final BloomDisc corona = head.parts.whereType<BloomDisc>().firstWhere(
    (BloomDisc disc) => disc.fill == FlowerColors.daffodilCorona1,
  );
  final BloomDisc recoloured = out.whereType<BloomDisc>().firstWhere(
    (BloomDisc disc) => disc.fill == _daffodilCorona,
  );
  expect(
    (recoloured.cx, recoloured.cy, recoloured.r),
    (corona.cx, corona.cy, corona.r),
    reason: '${head.name} corona place',
  );
  expect(recoloured.strokeColor, corona.strokeColor, reason: head.name);
  expect(recoloured.strokeWidth, corona.strokeWidth, reason: head.name);
  for (final Color fill in <Color>[
    FlowerColors.daffodilCorona2,
    FlowerColors.daffodilCorona3,
  ]) {
    final BloomDisc before = head.parts.whereType<BloomDisc>().firstWhere(
      (BloomDisc disc) => disc.fill == fill,
    );
    final BloomDisc after = out.whereType<BloomDisc>().firstWhere(
      (BloomDisc disc) => disc.fill == fill,
    );
    expect(
      Offset(after.cx, after.cy) == Offset(before.cx, before.cy),
      isFalse,
      reason: '${head.name} moves the $fill disc',
    );
    expect(
      (Offset(after.cx, after.cy) - Offset(corona.cx, corona.cy)).distance +
          after.r,
      lessThanOrEqualTo(corona.r),
      reason: '${head.name} keeps the $fill disc inside the corona',
    );
    expect(after.strokeColor, before.strokeColor, reason: head.name);
    expect(after.strokeWidth, before.strokeWidth, reason: head.name);
  }
}
