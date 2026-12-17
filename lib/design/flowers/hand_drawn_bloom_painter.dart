import 'dart:math' as math;

import 'package:flutter/rendering.dart';

import 'hand_drawn_bloom.dart';

void paintHandDrawnMarks(
  Canvas canvas,
  List<HandDrawnMark> marks, {
  Color Function(Color)? recolour,
}) {
  final Paint ink = Paint()
    ..style = PaintingStyle.fill
    ..isAntiAlias = true;
  for (final HandDrawnMark mark in marks) {
    ink.color = recolour == null ? mark.colour : recolour(mark.colour);
    canvas.drawPath(mark.path, ink);
  }
}

class HandDrawnBloomPainter extends CustomPainter {
  const HandDrawnBloomPainter({
    required this.marks,
    required this.viewBox,
    this.recolour,
  });

  final List<HandDrawnMark> marks;
  final Size viewBox;
  final Color Function(Color)? recolour;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || viewBox.isEmpty) {
      return;
    }
    final double scale = math.min(
      size.width / viewBox.width,
      size.height / viewBox.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - viewBox.width * scale) / 2,
      (size.height - viewBox.height * scale) / 2,
    );
    canvas.scale(scale);
    paintHandDrawnMarks(canvas, marks, recolour: recolour);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HandDrawnBloomPainter oldDelegate) =>
      !identical(oldDelegate.marks, marks) ||
      oldDelegate.viewBox != viewBox ||
      oldDelegate.recolour != recolour;
}
