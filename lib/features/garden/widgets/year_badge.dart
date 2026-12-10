import 'dart:math' as math;

import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:flutter/widgets.dart';

const double yearBadgeSize = 58;

const Color _paper = Color(0xFFF8EFDD);
const Color _ink = Color(0xFF2B2320);
const Color _coralDeep = Color(0xFF903B4C);
const Color _cream = Color.fromRGBO(251, 243, 228, 1);
const double _tapeTilt = -0.14;

class YearBadge extends StatelessWidget {
  const YearBadge({super.key, required this.year, required this.quiet});

  final int year;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: yearBadgeSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Positioned(
            left: 3,
            top: 0,
            width: 52,
            height: 52,
            child: CustomPaint(painter: _CirclePainter(quiet: quiet)),
          ),
          Positioned(
            left: 2,
            top: 38,
            width: 54,
            height: 19,
            child: Transform.rotate(
              angle: _tapeTilt,
              child: CustomPaint(
                painter: const _TapePainter(),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Text(
                      '$year',
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontFamily: TypographyTokens.accent,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1,
                        color: _ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  const _CirclePainter({required this.quiet});

  static const double _glyphScale = 1.1;
  static const double _glyphStroke = 2;

  final bool quiet;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = size.center(Offset.zero);
    final double radius = size.width / 2;
    canvas.drawCircle(
      centre,
      radius,
      Paint()..color = quiet ? _ink.withValues(alpha: 0.28) : Palette.coral,
    );
    canvas.drawCircle(
      centre,
      radius - 0.75,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = quiet ? _cream.withValues(alpha: 0.7) : _coralDeep,
    );
    canvas.save();
    canvas.translate(centre.dx - 13.2, 6);
    canvas.scale(_glyphScale);
    canvas.drawPath(
      meadowBloomOnHillGlyph(),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _glyphStroke / _glyphScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _cream,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CirclePainter oldDelegate) => oldDelegate.quiet != quiet;
}

class _TapePainter extends CustomPainter {
  const _TapePainter();

  static const double _tooth = 2.4;

  @override
  void paint(Canvas canvas, Size size) {
    final Path tape = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0);
    for (double y = 0; y < size.height; y += _tooth * 2) {
      tape.lineTo(size.width - _tooth, math.min(y + _tooth, size.height));
      tape.lineTo(size.width, math.min(y + _tooth * 2, size.height));
    }
    tape.lineTo(0, size.height);
    for (double y = size.height; y > 0; y -= _tooth * 2) {
      tape.lineTo(_tooth, math.max(y - _tooth, 0));
      tape.lineTo(0, math.max(y - _tooth * 2, 0));
    }
    tape.close();
    canvas.drawShadow(tape, _ink, 1.5, false);
    canvas.drawPath(tape, Paint()..color = _paper.withValues(alpha: 0.95));
    canvas.drawPath(
      tape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = _ink.withValues(alpha: 0.22),
    );
  }

  @override
  bool shouldRepaint(_TapePainter oldDelegate) => false;
}
