import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/domain/mood/flower_kind.dart';

import 'bloom_part.dart';
import 'bloom_part_painter.dart';
import 'flower_palette.dart';
import 'flower_spec.dart';

const double _creasePenStart = 0.8;
const double _creasePenEnd = 0.08;
const double _flattenStep = 1.6;
const int _crescentSteps = 14;
const int _spiralSteps = 16;

const Color _roseOuterTone = Color(0xFFC95B69);
const Color _roseInnerTone = Color(0xFFB94C5B);
const Color _roseLip = Color(0xFFE88993);

const Color _peonyCoreShade = Color(0xFFD2667A);
const Color _peonyCoreLip = Color(0xFFEE98A6);
const Color _peonyCrease = Color(0xFFC95F72);
final Map<Color, Color> _peonyShadeOf = <Color, Color>{
  FlowerColors.peonyPetalLight: Color(0xFFE6909F),
  FlowerColors.peonyPetalMid: Color(0xFFDD8294),
};
final Map<Color, Color> _peonyLipOf = <Color, Color>{
  FlowerColors.peonyPetalLight: Color(0xFFFAC9CF),
  FlowerColors.peonyPetalMid: Color(0xFFF6B9C2),
};

const Color _poppyTopShade = Color(0xFFB8392D);
const Color _poppyLip = Color(0xFFEE7769);
const Color _poppyCrease = Color(0xFF9C3328);
const Color _poppyPod = Color(0xFF7E8458);
final Map<Color, Color> _poppyShadeOf = <Color, Color>{
  FlowerColors.poppyLobe: Color(0xFFC9443A),
  FlowerColors.poppyLobeShade: Color(0xFFBD3D31),
};

const Color _daffodilBackRing = Color(0xFFEDD06E);
const Color _daffodilPetalCrease = Color(0xFFD8B84A);
const Color _daffodilCorona = Color(0xFFF6C35E);
const Color _daffodilBand = Color(0xFFF0A838);
const Color _daffodilLipCrease = Color(0xFFC9821F);
const Color _daffodilInnerCup = Color(0xFFCB7A17);
const List<double> _daffodilLipDegrees = <double>[-150, -100, -40, 20, 80, 150];

List<BloomPart> shadedBloomHead(FlowerKind kind, List<BloomPart> head) =>
    switch (kind) {
      FlowerKind.rose => _rose(head),
      FlowerKind.peony => _peony(head, _creaseWidth(kind, 0.42)),
      FlowerKind.poppy => _poppy(head, _creaseWidth(kind, 0.42)),
      FlowerKind.daffodil => _daffodil(head, _creaseWidth(kind, 0.4)),
      FlowerKind.sunflower ||
      FlowerKind.chrysanthemum ||
      FlowerKind.lavender ||
      FlowerKind.aster ||
      FlowerKind.bleedingHeart ||
      FlowerKind.redSpiderLily ||
      FlowerKind.wiltingRose ||
      FlowerKind.thistle => head,
    };

double _creaseWidth(FlowerKind kind, double share) =>
    flowerSpecFor(kind).strokeWidth * share;

typedef _Ellipse = ({double cx, double cy, double rx, double ry});

_Ellipse? _ellipseOf(BloomPart part) => switch (part) {
  BloomDisc(:final double cx, :final double cy, :final double r) => (
    cx: cx,
    cy: cy,
    rx: r,
    ry: r,
  ),
  BloomOval(
    :final double cx,
    :final double cy,
    :final double rx,
    :final double ry,
    rotationDeg: 0,
  ) =>
    (cx: cx, cy: cy, rx: rx, ry: ry),
  BloomOval() || BloomOvalRing() || BloomShape() => null,
};

BloomDisc? _discFilled(List<BloomPart> head, Color fill) {
  for (final BloomPart part in head) {
    if (part is BloomDisc && part.fill == fill) {
      return part;
    }
  }
  return null;
}

double _degreesTo(double x0, double y0, double x1, double y1) =>
    math.atan2(y1 - y0, x1 - x0) * 180 / math.pi;

List<Offset> _crescent(
  _Ellipse at,
  double directionDeg,
  double spanDeg,
  double thick, {
  required double inset,
}) {
  final double direction = directionDeg * math.pi / 180;
  final double span = spanDeg * math.pi / 180;
  Offset on(double a, double k) =>
      Offset(at.cx + math.cos(a) * at.rx * k, at.cy + math.sin(a) * at.ry * k);
  final List<Offset> outer = <Offset>[];
  final List<Offset> inner = <Offset>[];
  for (int i = 0; i <= _crescentSteps; i++) {
    final double t = i / _crescentSteps;
    final double a = direction - span + 2 * span * t;
    outer.add(on(a, 1 - inset));
    inner.add(on(a, 1 - inset - thick * math.sin(math.pi * t)));
  }
  final List<Offset> back = inner.reversed.toList();
  return <Offset>[...outer, ...back.sublist(1, back.length - 1)];
}

List<BloomCmd> _spline(List<Offset> points, {required bool closed}) {
  final int n = points.length;
  Offset at(int i) =>
      closed ? points[(i % n + n) % n] : points[i.clamp(0, n - 1)];
  final int last = closed ? n : n - 1;
  return <BloomCmd>[
    BloomMoveTo(points.first.dx, points.first.dy),
    for (int i = 0; i < last; i++)
      BloomCubicTo(
        at(i).dx + (at(i + 1).dx - at(i - 1).dx) / 6,
        at(i).dy + (at(i + 1).dy - at(i - 1).dy) / 6,
        at(i + 1).dx - (at(i + 2).dx - at(i).dx) / 6,
        at(i + 1).dy - (at(i + 2).dy - at(i).dy) / 6,
        at(i + 1).dx,
        at(i + 1).dy,
      ),
  ];
}

BloomShape _tone(List<Offset> points, Color fill) => BloomShape(
  commands: _spline(points, closed: true),
  close: true,
  fill: fill,
  strokeWidth: 0,
);

BloomShape _crease(List<Offset> points, Color stroke, double width) =>
    BloomShape(
      commands: _spline(points, closed: false),
      penStart: _creasePenStart,
      penEnd: _creasePenEnd,
      strokeColor: stroke,
      strokeWidth: width,
    );

BloomDisc _disc(
  BloomDisc from, {
  double? cx,
  double? cy,
  double? r,
  Color? fill,
}) => BloomDisc(
  cx: cx ?? from.cx,
  cy: cy ?? from.cy,
  r: r ?? from.r,
  fill: fill ?? from.fill,
  strokeColor: from.strokeColor,
  strokeWidth: from.strokeWidth,
  strokeCap: from.strokeCap,
  strokeJoin: from.strokeJoin,
);

BloomDisc _flatDisc(double cx, double cy, double r, Color fill) =>
    BloomDisc(cx: cx, cy: cy, r: r, fill: fill, strokeWidth: 0);

List<BloomPart> _rose(List<BloomPart> head) {
  final BloomDisc? disc = _discFilled(head, FlowerColors.roseDisc);
  if (disc == null) {
    return head;
  }
  final List<BloomShape> arcs = <BloomShape>[
    for (final BloomPart part in head)
      if (part is BloomShape && part.strokeColor == null && !part.close) part,
  ];
  if (arcs.length < 2) {
    return head;
  }
  final Offset centre = Offset(disc.cx, disc.cy);
  final double outerReach = (_flattened(arcs[1]).first - centre).distance;
  final _Ellipse face = (cx: disc.cx, cy: disc.cy, rx: disc.r, ry: disc.r);
  final List<BloomPart> tones = <BloomPart>[
    _spiralTone(arcs[0], centre, outerReach, _roseOuterTone),
    _spiralTone(arcs[1], centre, outerReach * 0.55, _roseInnerTone),
    _tone(_crescent(face, 195, 52, 0.16, inset: 0.06), _roseLip),
  ];
  return List<BloomPart>.unmodifiable(<BloomPart>[
    for (final BloomPart part in head) ...<BloomPart>[
      if (identical(part, arcs[0])) ...tones,
      part,
    ],
  ]);
}

List<Offset> _flattened(BloomShape shape) {
  final List<Offset> points = <Offset>[];
  for (final PathMetric metric in bloomShapePath(shape).computeMetrics()) {
    final int n = math.max(4, (metric.length / _flattenStep).ceil());
    for (int i = 0; i <= n; i++) {
      final Tangent? tangent = metric.getTangentForOffset(
        metric.length * i / n,
      );
      if (tangent != null) {
        points.add(tangent.position);
      }
    }
  }
  if (points.length < 2) {
    throw ArgumentError('A rose arc has no length to shade');
  }
  return points;
}

BloomShape _spiralTone(
  BloomShape arc,
  Offset centre,
  double innerReach,
  Color fill,
) {
  final List<Offset> points = _flattened(arc);
  final Offset first = points.first - centre;
  final Offset last = points.last - centre;
  final double endAngle = last.direction;
  final double endReach = last.distance;
  double turnTo = first.direction;
  while (turnTo <= endAngle) {
    turnTo += math.pi * 2;
  }
  final List<Offset> spiral = <Offset>[
    for (int i = 1; i <= _spiralSteps; i++)
      centre +
          Offset.fromDirection(
            endAngle + (turnTo - endAngle) * i / _spiralSteps,
            endReach + (innerReach - endReach) * i / _spiralSteps,
          ),
  ];
  return BloomShape(
    commands: <BloomCmd>[
      BloomMoveTo(points.first.dx, points.first.dy),
      for (final Offset point in <Offset>[...points.skip(1), ...spiral])
        BloomLineTo(point.dx, point.dy),
    ],
    close: true,
    fill: fill,
    strokeWidth: 0,
  );
}

List<BloomPart> _peony(List<BloomPart> head, double creaseWidth) {
  final BloomDisc? core = _discFilled(head, FlowerColors.peonyCore);
  if (core == null) {
    return head;
  }
  final List<BloomPart> out = <BloomPart>[];
  for (final BloomPart part in head) {
    out.add(part);
    if (identical(part, core)) {
      final _Ellipse face = (cx: core.cx, cy: core.cy, rx: core.r, ry: core.r);
      out
        ..add(
          _tone(_crescent(face, -90, 80, 0.42, inset: 0.08), _peonyCoreShade),
        )
        ..add(_tone(_crescent(face, 90, 62, 0.18, inset: 0.08), _peonyCoreLip));
      continue;
    }
    final Color? fill = part.fill;
    final Color? shade = _peonyShadeOf[fill];
    final Color? lip = _peonyLipOf[fill];
    if (part is! BloomDisc || shade == null || lip == null) {
      continue;
    }
    final _Ellipse petal = (cx: part.cx, cy: part.cy, rx: part.r, ry: part.r);
    final double toward = _degreesTo(part.cx, part.cy, core.cx, core.cy);
    out
      ..add(_tone(_crescent(petal, toward, 70, 0.34, inset: 0.07), shade))
      ..add(_tone(_crescent(petal, toward + 180, 52, 0.2, inset: 0.07), lip));
    if (part.cy > core.cy + part.r * 0.3) {
      final double away = (toward + 180) * math.pi / 180;
      final double ux = math.cos(away);
      final double uy = math.sin(away);
      final double r = part.r;
      out.add(
        _crease(
          <Offset>[
            Offset(part.cx - ux * r * 0.05, part.cy - uy * r * 0.05),
            Offset(
              part.cx + ux * r * 0.32 + uy * r * 0.06,
              part.cy + uy * r * 0.32 - ux * r * 0.06,
            ),
            Offset(part.cx + ux * r * 0.6, part.cy + uy * r * 0.6),
          ],
          _peonyCrease,
          creaseWidth,
        ),
      );
    }
  }
  return List<BloomPart>.unmodifiable(out);
}

List<BloomPart> _poppy(List<BloomPart> head, double creaseWidth) {
  final BloomDisc? core = _discFilled(head, FlowerColors.poppyCore);
  if (core == null) {
    return head;
  }
  final List<({BloomPart part, _Ellipse at, Color shade})> lobes =
      <({BloomPart part, _Ellipse at, Color shade})>[
        for (final BloomPart part in head)
          if (_poppyShadeOf[part.fill] case final Color shade)
            if (_ellipseOf(part) case final _Ellipse at)
              (part: part, at: at, shade: shade),
      ];
  if (lobes.isEmpty) {
    return head;
  }
  final BloomPart top = lobes.reduce((a, b) => b.at.cy < a.at.cy ? b : a).part;
  final List<BloomPart> out = <BloomPart>[];
  for (final BloomPart part in head) {
    out.add(part);
    final ({BloomPart part, _Ellipse at, Color shade})? lobe = lobes
        .where((candidate) => identical(candidate.part, part))
        .firstOrNull;
    if (lobe == null) {
      continue;
    }
    final _Ellipse at = lobe.at;
    final bool isTop = identical(part, top);
    final double toward = _degreesTo(at.cx, at.cy, core.cx, core.cy);
    out.add(
      _tone(
        _crescent(at, toward, 74, isTop ? 0.5 : 0.34, inset: 0.07),
        isTop ? _poppyTopShade : lobe.shade,
      ),
    );
    if (isTop) {
      continue;
    }
    out.add(
      _tone(_crescent(at, toward + 180, 50, 0.18, inset: 0.07), _poppyLip),
    );
    final double away = (toward + 180) * math.pi / 180;
    final double ux = math.cos(away);
    final double uy = math.sin(away);
    final double r = (at.rx + at.ry) / 2;
    out.add(
      _crease(
        <Offset>[
          Offset(at.cx - ux * r * 0.15, at.cy - uy * r * 0.15),
          Offset(
            at.cx + ux * r * 0.22 + uy * r * 0.08,
            at.cy + uy * r * 0.22 - ux * r * 0.08,
          ),
          Offset(at.cx + ux * r * 0.55, at.cy + uy * r * 0.55),
        ],
        _poppyCrease,
        creaseWidth,
      ),
    );
  }
  out.add(
    _flatDisc(core.cx, core.cy - core.r * 0.12, core.r * 0.36, _poppyPod),
  );
  return List<BloomPart>.unmodifiable(out);
}

BloomOvalRing _ringHalf(
  BloomOvalRing ring, {
  required bool back,
  Color? fill,
}) => BloomOvalRing(
  count: ring.count ~/ 2,
  cx: ring.cx,
  cy: ring.cy,
  rx: ring.rx,
  ry: ring.ry,
  startDeg: ring.startDeg + (back ? ring.stepDeg : 0),
  stepDeg: ring.stepDeg * 2,
  pivotX: ring.pivotX,
  pivotY: ring.pivotY,
  fill: fill ?? ring.fill,
  strokeColor: ring.strokeColor,
  strokeWidth: ring.strokeWidth,
  strokeCap: ring.strokeCap,
  strokeJoin: ring.strokeJoin,
);

List<BloomPart> _daffodil(List<BloomPart> head, double creaseWidth) {
  final BloomOvalRing? ring = head.whereType<BloomOvalRing>().firstOrNull;
  final BloomDisc? corona = _discFilled(head, FlowerColors.daffodilCorona1);
  if (ring == null || corona == null) {
    return head;
  }
  final double reach = corona.r;
  final List<BloomPart> out = <BloomPart>[];
  for (final BloomPart part in head) {
    if (identical(part, ring)) {
      out
        ..add(_ringHalf(ring, back: true, fill: _daffodilBackRing))
        ..add(_ringHalf(ring, back: false));
      final double length = (ring.pivotY - ring.cy) + ring.ry;
      final double from = reach * 1.15;
      for (int i = 0; i < ring.count; i++) {
        final double a =
            (ring.startDeg + ring.stepDeg * i - 90) * math.pi / 180;
        final double ux = math.cos(a);
        final double uy = math.sin(a);
        out.add(
          _crease(
            <Offset>[
              Offset(ring.pivotX + ux * from, ring.pivotY + uy * from),
              Offset(
                ring.pivotX + ux * (from + length * 0.3) - uy * length * 0.03,
                ring.pivotY + uy * (from + length * 0.3) + ux * length * 0.03,
              ),
              Offset(
                ring.pivotX + ux * length * 0.86,
                ring.pivotY + uy * length * 0.86,
              ),
            ],
            _daffodilPetalCrease,
            creaseWidth,
          ),
        );
      }
      continue;
    }
    if (identical(part, corona)) {
      out
        ..add(_disc(corona, fill: _daffodilCorona))
        ..add(
          _flatDisc(
            corona.cx + reach * 0.06,
            corona.cy + reach * 0.08,
            reach * 0.78,
            _daffodilBand,
          ),
        );
      for (final double degrees in _daffodilLipDegrees) {
        final double a = degrees * math.pi / 180;
        final Offset along = Offset(math.cos(a), math.sin(a));
        final Offset centre = Offset(corona.cx, corona.cy);
        out.add(
          _crease(
            <Offset>[
              centre + along * reach * 0.8,
              centre + along * reach * 0.94,
            ],
            _daffodilLipCrease,
            creaseWidth * 0.9,
          ),
        );
      }
      continue;
    }
    if (part is BloomDisc && part.fill == FlowerColors.daffodilCorona2) {
      out
        ..add(
          _disc(part, cx: part.cx + reach * 0.1, cy: part.cy + reach * 0.13),
        )
        ..add(
          _flatDisc(
            part.cx + reach * 0.16,
            part.cy + reach * 0.21,
            part.r * 0.6,
            _daffodilInnerCup,
          ),
        );
      continue;
    }
    if (part is BloomDisc && part.fill == FlowerColors.daffodilCorona3) {
      out.add(
        _disc(
          part,
          cx: part.cx + reach * 0.18,
          cy: part.cy + reach * 0.24,
          r: part.r * 0.75,
        ),
      );
      continue;
    }
    out.add(part);
  }
  return List<BloomPart>.unmodifiable(out);
}
