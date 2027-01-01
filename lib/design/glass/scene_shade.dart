import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'shared_backdrop.dart';

class SceneShade extends StatelessWidget {
  const SceneShade({
    super.key,
    required this.color,
    required this.borderRadius,
    required this.child,
    this.inset = 0,
  });

  final Color color;
  final BorderRadius borderRadius;
  final double inset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ValueListenable<double>? shade = SharedBackdrop.maybeOf(context)
        ?.sceneShade;
    if (shade == null) {
      return child;
    }
    return CustomPaint(
      painter: SceneShadePainter(
        shade: shade,
        color: color,
        borderRadius: borderRadius,
        inset: inset,
      ),
      child: child,
    );
  }
}

class SceneShadePainter extends CustomPainter {
  SceneShadePainter({
    required this.shade,
    required this.color,
    required this.borderRadius,
    required this.inset,
  }) : super(repaint: shade);

  final ValueListenable<double> shade;
  final Color color;
  final BorderRadius borderRadius;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final double alpha = shade.value.clamp(0.0, 1.0);
    if (alpha <= 0) {
      return;
    }
    final RRect inside = borderRadius
        .toRRect(Offset.zero & size)
        .deflate(inset);
    if (inside.isEmpty) {
      return;
    }
    canvas.drawRRect(inside, Paint()..color = color.withValues(alpha: alpha));
  }

  @override
  bool shouldRepaint(SceneShadePainter oldDelegate) =>
      !identical(oldDelegate.shade, shade) ||
      oldDelegate.color != color ||
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.inset != inset;
}
