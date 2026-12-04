import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/petal_art.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';

import 'opening_art.dart';
import 'opening_easing.dart';
import 'opening_layout.dart';
import 'opening_plan.dart';
import 'opening_pose.dart';
import 'opening_wind.dart';

OpeningPlan openingPlanFor(BuildContext context) =>
    openingPlan(still: MediaQuery.disableAnimationsOf(context));

double openingRevealAlpha(OpeningPlan plan, double seconds) =>
    1 -
    openingEaseInOutCubic(
      openingProgress(seconds, plan.reveal.start, plan.reveal.end),
    );

const double _discShrinkSeconds = 0.14;
const double _windAlphaLight = 0.62;
const double _windAlphaDark = 0.55;
const double _petalGrowth = 1.2;
const double _petalFadeIn = 0.08;
const double _offRight = 80;
const double _offVertical = 100;

const List<OpeningInk> _discInks = <OpeningInk>[
  OpeningInk.disc0,
  OpeningInk.disc1,
  OpeningInk.disc2,
  OpeningInk.disc3,
  OpeningInk.disc4,
  OpeningInk.disc5,
];

const List<OpeningInk> _leafInks = <OpeningInk>[
  OpeningInk.leftLeaf,
  OpeningInk.rightLeaf,
];

enum _GustLayer { behind, front }

class _StrokeArt {
  _StrokeArt(this.stroke) : line = OpeningPolyline(stroke.points);

  final OpeningStroke stroke;
  final OpeningPolyline line;
}

int _layerOf(OpeningInk ink) => switch (ink) {
  OpeningInk.leftLeaf => 1,
  OpeningInk.leftVein => 2,
  OpeningInk.rightLeaf => 3,
  OpeningInk.rightVein => 4,
  OpeningInk.stem => 5,
  OpeningInk.mound => 8,
  OpeningInk.tuft => 9,
  OpeningInk.disc0 => 20,
  OpeningInk.disc1 => 21,
  OpeningInk.disc2 => 22,
  OpeningInk.disc3 => 23,
  OpeningInk.disc4 => 24,
  OpeningInk.disc5 => 25,
  OpeningInk.crease => 40,
};

class _PlanArt {
  _PlanArt(OpeningPlan plan)
    : layered = List<_StrokeArt>.unmodifiable(
        <_StrokeArt>[
          for (final OpeningStroke stroke in plan.strokes) _StrokeArt(stroke),
        ]..sort(
          (_StrokeArt a, _StrokeArt b) =>
              _layerOf(a.stroke.ink).compareTo(_layerOf(b.stroke.ink)),
        ),
      ),
      sketchEnd = math.min(
        plan.washes.values
            .map((OpeningSpan wash) => wash.end)
            .fold(double.negativeInfinity, math.max),
        plan.bend.start,
      );

  final List<_StrokeArt> layered;
  final double sketchEnd;
}

final Expando<_PlanArt> _planArts = Expando<_PlanArt>('opening plan art');

_PlanArt _artFor(OpeningPlan plan) => _planArts[plan] ??= _PlanArt(plan);

final PetalArt _petalArt =
    petalArtFor(FlowerKind.peony) ??
    (throw StateError('There is no peony petal art.'));

class OpeningPainter extends CustomPainter {
  OpeningPainter({
    required this.plan,
    required this.seconds,
    required this.paper,
    required this.ink,
    required this.brightness,
    required this.shell,
    required this.topInset,
    required this.paintsPaper,
    required this.fade,
  });

  final OpeningPlan plan;
  final double seconds;
  final Color paper;
  final Color ink;
  final Brightness brightness;
  final ShellLayout shell;
  final double topInset;
  final bool paintsPaper;
  final double fade;

  @override
  void paint(Canvas canvas, Size size) {
    final OpeningLayout layout = OpeningLayout.of(size, shell, topInset);
    final _PlanArt art = _artFor(plan);
    final double t = seconds;
    final double alpha = openingRevealAlpha(plan, t) * fade;
    final OpeningWind wind = openingWind(plan, layout);
    if (paintsPaper && alpha > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = _faded(paper, alpha),
      );
    }
    if (fade > 0) {
      _paintGusts(canvas, wind, layout, t, _GustLayer.behind);
    }
    if (alpha > 0) {
      canvas
        ..save()
        ..translate(layout.origin.dx, layout.origin.dy)
        ..scale(layout.scale);
      if (!plan.still && t < art.sketchEnd) {
        _paintSketch(canvas, art, t, alpha);
      } else {
        _paintPosed(canvas, t, alpha);
      }
      canvas.restore();
    }
    if (fade > 0) {
      _paintGusts(canvas, wind, layout, t, _GustLayer.front);
      _paintPieces(canvas, wind.pieces, layout, t);
    }
  }

  void _paintSketch(Canvas canvas, _PlanArt art, double t, double alpha) {
    _wash(canvas, OpeningInk.leftLeaf, openingLeftLeafWashBlob, t, () {
      canvas.drawPath(
        openingLeftLeafPath,
        _fill(_shapeFill(openingLeftLeafShape), alpha),
      );
    });
    _wash(canvas, OpeningInk.rightLeaf, openingRightLeafWashBlob, t, () {
      canvas.drawPath(
        openingRightLeafPath,
        _fill(_shapeFill(openingRightLeafShape), alpha),
      );
    });
    _wash(canvas, OpeningInk.mound, openingMoundWashBlob, t, () {
      canvas.drawPath(openingMoundFillPath, _fill(openingMoundFill, alpha));
    });
    for (int d = 0; d < openingDiscs.length; d++) {
      final BloomDisc disc = openingDiscs[d];
      _wash(canvas, _discInks[d], openingDiscWashBlobs[d], t, () {
        canvas.drawCircle(
          Offset(disc.cx, disc.cy),
          disc.r,
          _fill(_discFill(disc), alpha),
        );
      });
    }
    for (final _StrokeArt stroke in art.layered) {
      final OpeningStroke timing = stroke.stroke;
      if (t < timing.start) {
        continue;
      }
      final Paint paint = _inkPaint(timing.ink, alpha);
      if (t >= timing.end) {
        canvas.drawPath(stroke.line.path, paint);
        continue;
      }
      final double k = openingEaseInOutSine(
        openingProgress(t, timing.start, timing.end),
      );
      canvas.drawPath(stroke.line.upTo(k * stroke.line.length), paint);
    }
  }

  void _wash(
    Canvas canvas,
    OpeningInk part,
    OpeningWashBlob blob,
    double t,
    VoidCallback paintPart,
  ) {
    final OpeningSpan span =
        plan.washes[part] ??
        (throw StateError('The plan has no wash for $part.'));
    final double growth = openingEaseOutCubic(
      openingProgress(t, span.start, span.end),
    );
    if (growth <= 0) {
      return;
    }
    canvas.save();
    if (growth < 1) {
      canvas.clipPath(openingWashBlobPath(blob, growth));
    }
    paintPart();
    canvas.restore();
  }

  void _paintPosed(Canvas canvas, double t, double alpha) {
    final OpeningPose pose = OpeningPose.of(openingBendAt(plan, t), t);
    for (int i = 0; i < _leafInks.length; i++) {
      final double? shed = plan.sheds[_leafInks[i]];
      if (shed != null && t >= shed) {
        continue;
      }
      canvas.save();
      pose.applyLeaf(canvas, i);
      _paintLeaf(canvas, i, alpha);
      canvas.restore();
    }
    final Path stem = Path()
      ..moveTo(50, 190)
      ..cubicTo(
        46 + 0.12 * pose.dx,
        150,
        53 + 0.5 * pose.dx,
        116,
        50 + pose.dx,
        92 + pose.dy,
      );
    canvas.drawPath(stem, _inkPaint(OpeningInk.stem, alpha));
    canvas
      ..drawPath(openingMoundFillPath, _fill(openingMoundFill, alpha))
      ..drawPath(openingMoundTopPath, _inkPaint(OpeningInk.mound, alpha));
    for (final Path tuft in openingTuftPaths) {
      canvas.drawPath(tuft, _inkPaint(OpeningInk.tuft, alpha));
    }
    canvas.save();
    pose.applyHead(canvas, spinDegrees: openingHeadSpinAt(plan, t));
    double coreScale = 1;
    for (int d = 0; d < openingDiscs.length; d++) {
      final BloomDisc disc = openingDiscs[d];
      final double? shed = plan.sheds[_discInks[d]];
      final double shrink = shed == null || t < shed
          ? 1
          : 1 -
                openingEaseInOutCubic(
                  openingProgress(t, shed, shed + _discShrinkSeconds),
                );
      if (d == openingDiscs.length - 1) {
        coreScale = shrink;
      }
      if (shrink <= 0) {
        continue;
      }
      final Offset centre = Offset(disc.cx, disc.cy);
      canvas
        ..drawCircle(centre, disc.r * shrink, _fill(_discFill(disc), alpha))
        ..drawCircle(centre, disc.r * shrink, _inkPaint(_discInks[d], alpha));
    }
    if (coreScale > 0) {
      canvas
        ..translate(openingCoreCentre.dx, openingCoreCentre.dy)
        ..scale(coreScale)
        ..translate(-openingCoreCentre.dx, -openingCoreCentre.dy)
        ..drawPath(openingCreasePath, _inkPaint(OpeningInk.crease, alpha));
    }
    canvas.restore();
  }

  void _paintLeaf(Canvas canvas, int index, double alpha) {
    final (
      BloomShape leaf,
      Path outline,
      Path vein,
      OpeningInk outlineInk,
      OpeningInk veinInk,
    ) = index == 0
        ? (
            openingLeftLeafShape,
            openingLeftLeafPath,
            openingLeftVeinPath,
            OpeningInk.leftLeaf,
            OpeningInk.leftVein,
          )
        : (
            openingRightLeafShape,
            openingRightLeafPath,
            openingRightVeinPath,
            OpeningInk.rightLeaf,
            OpeningInk.rightVein,
          );
    canvas
      ..drawPath(outline, _fill(_shapeFill(leaf), alpha))
      ..drawPath(outline, _inkPaint(outlineInk, alpha))
      ..drawPath(vein, _inkPaint(veinInk, alpha));
  }

  void _paintGusts(
    Canvas canvas,
    OpeningWind wind,
    OpeningLayout layout,
    double t,
    _GustLayer layer,
  ) {
    final double windAlpha =
        switch (brightness) {
          Brightness.light => _windAlphaLight,
          Brightness.dark => _windAlphaDark,
        } *
        fade;
    final Paint paint = Paint()
      ..color = ink.withValues(alpha: ink.a * windAlpha)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas
      ..save()
      ..translate(layout.origin.dx, layout.origin.dy)
      ..scale(layout.scale);
    for (final OpeningGustPath gust in wind.gusts) {
      final OpeningSpan? drawn = gust.drawnAt(t);
      if (drawn == null) {
        continue;
      }
      final OpeningSpan? behind = gust.behind;
      final List<OpeningSpan> fills = switch ((layer, behind)) {
        (_GustLayer.behind, null) => const <OpeningSpan>[],
        (_GustLayer.behind, final OpeningSpan behind) => <OpeningSpan>[behind],
        (_GustLayer.front, null) => <OpeningSpan>[
          OpeningSpan(0, gust.line.length),
        ],
        (_GustLayer.front, final OpeningSpan behind) => <OpeningSpan>[
          OpeningSpan(0, behind.start),
          OpeningSpan(behind.end, gust.line.length),
        ],
      };
      for (final OpeningSpan fill in fills) {
        final Path? ribbon = gust.line.ribbon(
          drawn.start,
          drawn.end,
          fillFrom: fill.start,
          fillTo: fill.end,
        );
        if (ribbon != null) {
          canvas.drawPath(ribbon, paint);
        }
      }
    }
    canvas.restore();
  }

  void _paintPieces(
    Canvas canvas,
    List<OpeningPiece> pieces,
    OpeningLayout layout,
    double t,
  ) {
    final Size size = layout.size;
    final double driftSize =
        _petalArt.sizeOn(layout.screen).longestSide * _petalGrowth;
    for (final OpeningPiece piece in pieces) {
      final OpeningPiecePlace? place = piece.placeAt(t);
      if (place == null) {
        continue;
      }
      final Offset centre = place.centre;
      if (centre.dx > size.width + _offRight ||
          centre.dy < -_offVertical ||
          centre.dy > size.height + _offVertical) {
        continue;
      }
      final double u = place.age;
      canvas
        ..save()
        ..translate(centre.dx, centre.dy)
        ..rotate(place.rotation);
      switch (piece) {
        case OpeningPetalPiece():
          final double side =
              piece.startSize +
              (driftSize - piece.startSize) * openingEaseOut(openingClamp01(u));
          canvas.scale(place.flip, 1);
          _petalArt.paint(
            canvas,
            size: Size.square(side),
            opacity: math.min(1, u / _petalFadeIn) * fade,
            alternate: piece.alternate,
          );
        case OpeningLeafPiece():
          final Offset leafCentre = openingLeafCentres[piece.leaf];
          canvas
            ..scale(place.flip * layout.scale, layout.scale)
            ..translate(-leafCentre.dx, -leafCentre.dy);
          _paintLeaf(canvas, piece.leaf, fade);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(OpeningPainter oldDelegate) =>
      oldDelegate.seconds != seconds ||
      oldDelegate.plan != plan ||
      oldDelegate.paper != paper ||
      oldDelegate.ink != ink ||
      oldDelegate.brightness != brightness ||
      oldDelegate.shell != shell ||
      oldDelegate.topInset != topInset ||
      oldDelegate.paintsPaper != paintsPaper ||
      oldDelegate.fade != fade;
}

Color _faded(Color color, double alpha) =>
    color.withValues(alpha: color.a * alpha);

Paint _fill(Color color, double alpha) => Paint()
  ..color = _faded(color, alpha)
  ..style = PaintingStyle.fill
  ..isAntiAlias = true;

Color _shapeFill(BloomShape shape) =>
    shape.fill ?? (throw StateError('The leaf shape has no fill.'));

Color _discFill(BloomDisc disc) =>
    disc.fill ?? (throw StateError('A petal disc has no fill.'));

(Color, double) _inkOf(OpeningInk ink) => switch (ink) {
  OpeningInk.disc0 ||
  OpeningInk.disc1 ||
  OpeningInk.disc2 ||
  OpeningInk.disc3 ||
  OpeningInk.disc4 ||
  OpeningInk.disc5 => (openingPetalInk, openingPetalInkWidth),
  OpeningInk.crease => _shapeInk(openingCreaseShape),
  OpeningInk.stem => _shapeInk(openingStemShape),
  OpeningInk.mound => (openingMoundInk, openingMoundInkWidth),
  OpeningInk.tuft => (openingTuftInk, openingTuftInkWidth),
  OpeningInk.leftLeaf => _shapeInk(openingLeftLeafShape),
  OpeningInk.leftVein => _shapeInk(openingLeftVeinShape),
  OpeningInk.rightLeaf => _shapeInk(openingRightLeafShape),
  OpeningInk.rightVein => _shapeInk(openingRightVeinShape),
};

(Color, double) _shapeInk(BloomShape shape) => (
  shape.strokeColor ?? (throw StateError('A plant shape has no ink.')),
  shape.strokeWidth ?? (throw StateError('A plant shape has no width.')),
);

Paint _inkPaint(OpeningInk ink, double alpha) {
  final (Color colour, double width) = _inkOf(ink);
  final bool petal = switch (ink) {
    OpeningInk.disc0 ||
    OpeningInk.disc1 ||
    OpeningInk.disc2 ||
    OpeningInk.disc3 ||
    OpeningInk.disc4 ||
    OpeningInk.disc5 => true,
    OpeningInk.crease ||
    OpeningInk.stem ||
    OpeningInk.mound ||
    OpeningInk.tuft ||
    OpeningInk.leftLeaf ||
    OpeningInk.leftVein ||
    OpeningInk.rightLeaf ||
    OpeningInk.rightVein => false,
  };
  return Paint()
    ..color = _faded(colour, alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = petal ? StrokeCap.butt : StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;
}
