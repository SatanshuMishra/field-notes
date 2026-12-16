import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/bloom_part_painter.dart';
import 'package:field_notes/design/flowers/flower_spec.dart';
import 'package:field_notes/design/flowers/hand_drawn_bloom.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:flutter_test/flutter_test.dart';

const List<FlowerKind> _moodOrder = <FlowerKind>[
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

const Color _petal = Color(0xFFF2A9B2);
const Color _ink = Color(0xFF4A3B2E);

List<HandDrawnMark> _draw(FlowerSpec spec, List<BloomPart> parts, int seed) =>
    handDrawnBloom(
      parts,
      strokeColor: spec.strokeColor,
      strokeWidth: spec.strokeWidth,
      seed: seed,
    );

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
  BloomShape() => bloomShapePath(part).getBounds(),
};

bool _within(Rect inner, Rect outer) =>
    inner.left >= outer.left - 1e-9 &&
    inner.top >= outer.top - 1e-9 &&
    inner.right <= outer.right + 1e-9 &&
    inner.bottom <= outer.bottom + 1e-9;

void main() {
  test('the same parts and seed give the same drawing', () {
    final FlowerSpec rose = flowerSpecFor(FlowerKind.rose);
    final List<HandDrawnMark> first = _draw(rose, rose.parts!, 4);
    final List<HandDrawnMark> second = _draw(rose, rose.parts!, 4);
    final List<HandDrawnMark> other = _draw(rose, rose.parts!, 5);

    expect(first, isNotEmpty);
    expect(second.length, first.length);
    for (int i = 0; i < first.length; i++) {
      expect(second[i].kind, first[i].kind);
      expect(second[i].colour, first[i].colour);
      final Rect a = first[i].path.getBounds();
      final Rect b = second[i].path.getBounds();
      expect(b.left, closeTo(a.left, 0.001));
      expect(b.top, closeTo(a.top, 0.001));
      expect(b.right, closeTo(a.right, 0.001));
      expect(b.bottom, closeTo(a.bottom, 0.001));
    }
    final bool differs = <bool>[
      for (int i = 0; i < math.min(first.length, other.length); i++)
        (first[i].path.getBounds().topLeft - other[i].path.getBounds().topLeft)
                .distance >
            0.001,
    ].any((bool d) => d);
    expect(differs || other.length != first.length, isTrue);
  });

  test(
    'a closed filled part becomes an off-register wash and two pen strokes',
    () {
      final List<HandDrawnMark> marks = handDrawnBloom(
        const <BloomPart>[
          BloomDisc(
            cx: 22,
            cy: 22,
            r: 8,
            fill: _petal,
            strokeColor: _ink,
            strokeWidth: 1.2,
          ),
        ],
        strokeColor: const Color(0xFF000000),
        strokeWidth: 1,
        seed: 3,
      );

      expect(marks.map((HandDrawnMark m) => m.kind), <HandDrawnMarkKind>[
        HandDrawnMarkKind.wash,
        HandDrawnMarkKind.pen,
        HandDrawnMarkKind.pen,
      ]);
      expect(marks.first.colour, _petal);
      final Offset shift =
          marks.first.path.getBounds().center - const Offset(22, 22);
      expect(shift.dx, inInclusiveRange(0.1, 0.7));
      expect(-shift.dy, inInclusiveRange(0.1, 0.7));

      expect(marks[1].colour, _ink);
      expect(marks[2].colour, _ink);
      final Rect pens = marks[1].path.getBounds().expandToInclude(
        marks[2].path.getBounds(),
      );
      expect(
        _within(
          Rect.fromCircle(center: const Offset(22, 22), radius: 8).deflate(0.5),
          pens,
        ),
        isTrue,
        reason: 'pen strokes $pens cover the disc outline',
      );
    },
  );

  test('every mark stays on its shape', () {
    for (final FlowerKind kind in _moodOrder) {
      final FlowerSpec spec = flowerSpecFor(kind);
      final List<BloomPart> parts = spec.parts!;
      final int seed = _moodOrder.indexOf(kind) + 3;
      final List<HandDrawnMark> all = _draw(spec, parts, seed);
      int before = 0;
      for (int i = 0; i < parts.length; i++) {
        final List<HandDrawnMark> upTo = _draw(
          spec,
          parts.sublist(0, i + 1),
          seed,
        );
        final Rect allowed = _partBounds(parts[i]).inflate(1.6);
        for (final HandDrawnMark mark in upTo.sublist(before)) {
          expect(
            _within(mark.path.getBounds(), allowed),
            isTrue,
            reason:
                '${kind.name} part $i ${mark.kind.name} '
                '${mark.path.getBounds()} leaves $allowed',
          );
        }
        before = upTo.length;
      }
      expect(before, all.length);
    }
  });

  test('a tiny closed part keeps a wash and no pen', () {
    final List<HandDrawnMark> marks = handDrawnBloom(
      const <BloomPart>[
        BloomDisc(
          cx: 10,
          cy: 10,
          r: 1.2,
          fill: _petal,
          strokeColor: _ink,
          strokeWidth: 1,
        ),
      ],
      strokeColor: _ink,
      strokeWidth: 1,
      seed: 3,
    );

    expect(marks.map((HandDrawnMark m) => m.kind), <HandDrawnMarkKind>[
      HandDrawnMarkKind.wash,
    ]);
    final Offset centre = marks.single.path.getBounds().center;
    expect(centre.dx, closeTo(10, 0.01));
    expect(centre.dy, closeTo(10, 0.01));
  });

  test('each kind is drawn once and reused', () {
    final List<HandDrawnMark> head = handDrawnFlowerHead(FlowerKind.peony);
    final List<HandDrawnMark> plant = handDrawnPlant(FlowerKind.peony);

    expect(head, isNotEmpty);
    expect(plant, isNotEmpty);
    expect(identical(handDrawnFlowerHead(FlowerKind.peony), head), isTrue);
    expect(identical(handDrawnPlant(FlowerKind.peony), plant), isTrue);
  });
}
