import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart' show HSLColor;

import 'package:field_notes/design/flowers/hand_drawn_bloom.dart';

const double _inkStep = 2.4;
const double _smallest = 3.2;
const double _inkDarkening = 0.62;
const double _inkSaturating = 1.18;
const double _inkLeastLightness = 0.2;
const double _inkLeastLevel = 52 / 255;
const double _penShare = 0.012;
const double _thinnestPen = 0.45;
const double _thickestPen = 1.25;
const double _washLift = 0.06;
const double _washOpacity = 0.5;
const double _washShift = 0.6;

Color meadowInkOf(Color fill) {
  final HSLColor hsl = HSLColor.fromColor(fill.withValues(alpha: 1));
  final Color ink = hsl
      .withLightness(
        math.max(_inkLeastLightness, hsl.lightness * _inkDarkening),
      )
      .withSaturation(math.min(1, hsl.saturation * _inkSaturating))
      .toColor();
  final double brightest = math.max(ink.r, math.max(ink.g, ink.b));
  final Color lifted = brightest >= _inkLeastLevel || brightest == 0
      ? ink
      : Color.from(
          alpha: 1,
          red: ink.r * _inkLeastLevel / brightest,
          green: ink.g * _inkLeastLevel / brightest,
          blue: ink.b * _inkLeastLevel / brightest,
        );
  return lifted.withValues(alpha: fill.a);
}

Color meadowInkShareOf(Color share) => Color.from(
  alpha: share.a,
  red: share.r * _inkDarkening,
  green: share.g * _inkDarkening,
  blue: share.b * _inkDarkening,
);

Color _washOf(Color fill) {
  final HSLColor hsl = HSLColor.fromColor(fill.withValues(alpha: 1));
  return hsl
      .withLightness(math.min(1, hsl.lightness + _washLift))
      .toColor()
      .withValues(alpha: fill.a * _washOpacity);
}

class MeadowInk {
  MeadowInk({required this._seed});

  int _seed;

  int _nextSeed() => ++_seed;

  void wash(Canvas canvas, Path shape, Color fill) {
    for (final _Contour contour in _contoursOf(shape)) {
      if (!contour.closed || contour.points.length < 3 || contour.tiny) {
        continue;
      }
      final double off = math.min(_washShift, contour.size * 0.03);
      canvas.drawPath(
        handDrawnWash(
          contour.points,
          seed: _nextSeed(),
          rough: math.min(0.5, contour.size * 0.02),
          dx: off * 0.9,
          dy: -off * 0.75,
        ),
        Paint()..color = _washOf(fill),
      );
    }
  }

  void outline(
    Canvas canvas,
    Path shape,
    Color fill, {
    double weight = 1,
    double strength = 1,
    Color Function(Color fill) inkOf = meadowInkOf,
  }) {
    final Paint pen = Paint()..color = Color.lerp(fill, inkOf(fill), strength)!;
    for (final _Contour contour in _contoursOf(shape)) {
      if (contour.tiny) {
        continue;
      }
      final double width =
          (contour.size * _penShare).clamp(_thinnestPen, _thickestPen) * weight;
      for (final List<Offset> stroke in _strokesOf(contour)) {
        if (stroke.length < 2) {
          continue;
        }
        canvas.drawPath(
          handDrawnPen(
            stroke,
            width: width,
            seed: _nextSeed(),
            start: 0.62,
            end: 0.5,
            wobble: math.min(0.45, contour.size * 0.02),
            ramp: math.min(6.0, contour.size * 0.2),
            tail: math.min(8.0, contour.size * 0.25),
          ),
          pen,
        );
      }
    }
  }

  List<List<Offset>> _strokesOf(_Contour contour) {
    final List<Offset> points = contour.points;
    if (!contour.closed) {
      return <List<Offset>>[points];
    }
    final int n = points.length;
    final int k0 = (handDrawnRandom(_nextSeed())() * n).floor();
    final int half = n ~/ 2 + 1;
    Offset around(int i) => points[((k0 + i) % n + n) % n];
    return <List<Offset>>[
      <Offset>[for (int i = 0; i <= half; i++) around(i)],
      <Offset>[for (int i = 0; i < n - half + 2; i++) around(half + i - 1)],
    ];
  }
}

final class _Contour {
  const _Contour({
    required this.points,
    required this.closed,
    required this.size,
    required this.tiny,
  });

  final List<Offset> points;
  final bool closed;
  final double size;
  final bool tiny;
}

List<_Contour> _contoursOf(Path shape) => <_Contour>[
  for (final PathMetric metric in shape.computeMetrics())
    if (metric.length > 0) _sampled(metric),
];

_Contour _sampled(PathMetric metric) {
  final int n = math.max(4, (metric.length / _inkStep).ceil());
  final int count = metric.isClosed ? n : n + 1;
  final List<Offset> points = <Offset>[
    for (int i = 0; i < count; i++)
      metric.getTangentForOffset(metric.length * i / n)!.position,
  ];
  final Rect extent = _extentOf(points);
  return _Contour(
    points: points,
    closed: metric.isClosed,
    size: extent.width + extent.height,
    tiny: math.max(extent.width, extent.height) < _smallest,
  );
}

Rect _extentOf(List<Offset> points) {
  double left = double.infinity;
  double top = double.infinity;
  double right = double.negativeInfinity;
  double bottom = double.negativeInfinity;
  for (final Offset point in points) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}
