import 'package:flutter/widgets.dart';

Path _tulip(double cx, double top, double halfWidth, double base) => Path()
  ..moveTo(cx - halfWidth, top + 0.4)
  ..lineTo(cx - halfWidth * 0.5, top + 2)
  ..lineTo(cx, top)
  ..lineTo(cx + halfWidth * 0.5, top + 2)
  ..lineTo(cx + halfWidth, top + 0.4)
  ..cubicTo(
    cx + halfWidth,
    base - (base - top) * 0.45,
    cx + halfWidth * 0.55,
    base,
    cx,
    base,
  )
  ..cubicTo(
    cx - halfWidth * 0.55,
    base,
    cx - halfWidth,
    base - (base - top) * 0.45,
    cx - halfWidth,
    top + 0.4,
  )
  ..close();

Path meadowBloomOnHillGlyph() => Path()
  ..moveTo(2, 20.5)
  ..quadraticBezierTo(12, 15.6, 22, 20.5)
  ..moveTo(12, 18)
  ..lineTo(12, 11.4)
  ..addPath(_tulip(12, 3.4, 3.9, 11.4), Offset.zero)
  ..moveTo(12, 15.6)
  ..cubicTo(12.6, 13.6, 14.2, 12.6, 16.2, 12.6)
  ..cubicTo(15.8, 14.6, 14.2, 15.6, 12, 15.6)
  ..close();

final Path meadowShuffle = Path()
  ..moveTo(3.5, 7.5)
  ..lineTo(7, 7.5)
  ..cubicTo(11.5, 7.5, 12.5, 16.5, 17, 16.5)
  ..lineTo(20.5, 16.5)
  ..moveTo(3.5, 16.5)
  ..lineTo(7, 16.5)
  ..cubicTo(11.5, 16.5, 12.5, 7.5, 17, 7.5)
  ..lineTo(20.5, 7.5)
  ..moveTo(17.5, 4.5)
  ..lineTo(20.5, 7.5)
  ..lineTo(17.5, 10.5)
  ..moveTo(17.5, 13.5)
  ..lineTo(20.5, 16.5)
  ..lineTo(17.5, 19.5);

final Path meadowCamera = Path()
  ..addRRect(RRect.fromLTRBR(3, 7.5, 21, 19.5, const Radius.circular(3)))
  ..moveTo(8.5, 7.5)
  ..lineTo(10, 5)
  ..lineTo(14, 5)
  ..lineTo(15.5, 7.5)
  ..addOval(Rect.fromCircle(center: const Offset(12, 13.5), radius: 3.4));

final Path meadowSun = Path()
  ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4))
  ..moveTo(12, 2.5)
  ..lineTo(12, 4.5)
  ..moveTo(12, 19.5)
  ..lineTo(12, 21.5)
  ..moveTo(4.6, 4.6)
  ..lineTo(6, 6)
  ..moveTo(18, 18)
  ..lineTo(19.4, 19.4)
  ..moveTo(2.5, 12)
  ..lineTo(4.5, 12)
  ..moveTo(19.5, 12)
  ..lineTo(21.5, 12)
  ..moveTo(4.6, 19.4)
  ..lineTo(6, 18)
  ..moveTo(18, 6)
  ..lineTo(19.4, 4.6);

final Path meadowMoon = Path()
  ..moveTo(20, 14.5)
  ..arcToPoint(const Offset(9.5, 4), radius: const Radius.circular(8))
  ..arcToPoint(
    const Offset(20, 14.5),
    radius: const Radius.circular(8),
    largeArc: true,
    clockwise: false,
  )
  ..close();

final Path meadowBackChevron = Path()
  ..moveTo(15, 5)
  ..lineTo(8, 12)
  ..lineTo(15, 19);

final Path meadowNextChevron = Path()
  ..moveTo(9, 5)
  ..lineTo(16, 12)
  ..lineTo(9, 19);

final Path meadowCross = Path()
  ..moveTo(6, 6)
  ..lineTo(18, 18)
  ..moveTo(18, 6)
  ..lineTo(6, 18);

final Path meadowExpandCorners = Path()
  ..moveTo(4, 9)
  ..lineTo(4, 4)
  ..lineTo(9, 4)
  ..moveTo(20, 9)
  ..lineTo(20, 4)
  ..lineTo(15, 4)
  ..moveTo(4, 15)
  ..lineTo(4, 20)
  ..lineTo(9, 20)
  ..moveTo(20, 15)
  ..lineTo(20, 20)
  ..lineTo(15, 20);

final Path meadowCollapseCorners = Path()
  ..moveTo(9, 4)
  ..lineTo(9, 9)
  ..lineTo(4, 9)
  ..moveTo(15, 4)
  ..lineTo(15, 9)
  ..lineTo(20, 9)
  ..moveTo(9, 20)
  ..lineTo(9, 15)
  ..lineTo(4, 15)
  ..moveTo(15, 20)
  ..lineTo(15, 15)
  ..lineTo(20, 15);

final Path meadowFourSquares = Path()
  ..addRRect(RRect.fromLTRBR(3.5, 4, 10.5, 11, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(13.5, 4, 20.5, 11, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(3.5, 14, 10.5, 21, const Radius.circular(1.5)))
  ..addRRect(RRect.fromLTRBR(13.5, 14, 20.5, 21, const Radius.circular(1.5)));

final Path meadowCaretUp = Path()
  ..moveTo(6, 15)
  ..lineTo(12, 9)
  ..lineTo(18, 15);

final Path meadowCaretDown = Path()
  ..moveTo(6, 9)
  ..lineTo(12, 15)
  ..lineTo(18, 9);

final Path meadowLand = Path()
  ..moveTo(2.5, 19.5)
  ..lineTo(9, 9.5)
  ..lineTo(12.6, 14.8)
  ..lineTo(15.4, 11)
  ..lineTo(21.5, 19.5)
  ..close()
  ..addOval(Rect.fromCircle(center: const Offset(17, 5.8), radius: 2));

final Path meadowReplayArrow = Path()
  ..moveTo(4, 12)
  ..relativeArcToPoint(
    const Offset(2.4, -5.7),
    radius: const Radius.circular(8),
    largeArc: true,
    clockwise: false,
  )
  ..moveTo(4, 4)
  ..lineTo(4, 9)
  ..lineTo(9, 9);

final Path meadowSeasonLeaf = Path()
  ..moveTo(5, 19)
  ..cubicTo(5, 10, 10, 5, 19, 5)
  ..cubicTo(19, 14, 14, 19, 5, 19)
  ..close()
  ..moveTo(5, 19)
  ..lineTo(13, 11);

class MeadowGlyph extends StatelessWidget {
  const MeadowGlyph({
    super.key,
    required this.path,
    required this.size,
    required this.color,
    this.stroke = 2,
  });

  final Path path;
  final double size;
  final Color color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: MeadowStrokePainter(path: path, color: color, stroke: stroke),
    );
  }
}

class MeadowStrokePainter extends CustomPainter {
  const MeadowStrokePainter({
    required this.path,
    required this.color,
    required this.stroke,
  });

  final Path path;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(MeadowStrokePainter oldDelegate) =>
      !identical(oldDelegate.path, path) ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}
