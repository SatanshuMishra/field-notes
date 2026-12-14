import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/render/meadow_layers.dart';

class MeadowWaterMark {
  const MeadowWaterMark({
    required this.oval,
    required this.colour,
    required this.opacity,
    this.stroke,
  });

  final Rect oval;
  final Color colour;
  final double opacity;
  final double? stroke;

  Color get shade => colour.withValues(alpha: colour.a * opacity);

  Rect get bounds {
    final double? width = stroke;
    return width == null ? oval : oval.inflate(width / 2);
  }
}

Rect _unionOf(Iterable<Rect> rects) =>
    rects.reduce((Rect a, Rect b) => a.expandToInclude(b));

Rect? meadowWaterMarkLayerBounds(
  List<MeadowWaterMark> marks,
  List<MeadowImage> water,
) {
  if (marks.isEmpty || water.isEmpty) {
    return null;
  }
  final Rect wet = _unionOf(water.map((MeadowImage tile) => tile.rect));
  final Rect reach = _unionOf(marks.map((MeadowWaterMark mark) => mark.bounds))
      .inflate(1);
  if (!reach.overlaps(wet)) {
    return null;
  }
  return Rect.fromLTRB(
    wet.left,
    wet.top,
    math.min(wet.right, reach.right),
    wet.bottom,
  );
}

void paintMeadowWaterMarks(
  Canvas canvas, {
  required List<MeadowWaterMark> marks,
  required MeadowLayers layers,
}) {
  final Rect? bounds = meadowWaterMarkLayerBounds(marks, layers.water);
  if (bounds == null) {
    return;
  }
  canvas.saveLayer(bounds, Paint());
  for (final MeadowWaterMark mark in marks) {
    final double? stroke = mark.stroke;
    canvas.drawOval(
      mark.oval,
      Paint()
        ..color = mark.shade
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke ?? 0,
    );
  }
  layers.maskToWater(canvas);
  canvas.restore();
}
