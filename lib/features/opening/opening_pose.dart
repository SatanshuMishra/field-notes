import 'dart:math' as math;
import 'dart:ui';

const double openingFullBend = 0.85;
const Offset openingCoreCentre = Offset(50, 78);

const double _headSway = 16;
const double _headDrop = 1.6;
const double _headTurnDegrees = 15;
const Offset _headPivot = Offset(50, 92);

const List<Offset> _leafPivots = <Offset>[Offset(50, 148), Offset(50, 126)];
const List<double> _leafLean = <double>[9, 6];
const double _leafFlutter = 4;
const double _leafFlutterRate = 13;
const double _leafFlutterPhase = 1.7;
const double _stemFoot = 190;
const double _leafReachSpan = 98;

class OpeningPose {
  const OpeningPose({
    required this.dx,
    required this.dy,
    required this.headDegrees,
    required this.leafDegrees,
  });

  factory OpeningPose.of(double bend, double seconds) => OpeningPose(
    dx: _headSway * bend,
    dy: _headDrop * bend.abs(),
    headDegrees: _headTurnDegrees * bend,
    leafDegrees: List<double>.unmodifiable(<double>[
      for (int i = 0; i < _leafPivots.length; i++)
        bend * _leafLean[i] +
            _leafFlutter *
                bend *
                math.sin(_leafFlutterRate * seconds + _leafFlutterPhase * i),
    ]),
  );

  final double dx;
  final double dy;
  final double headDegrees;
  final List<double> leafDegrees;

  Offset head(Offset point, {double spinDegrees = 0}) =>
      _rotateAround(
        _rotateAround(point, openingCoreCentre, spinDegrees),
        _headPivot,
        headDegrees,
      ) +
      Offset(dx, dy);

  Offset leaf(int index, Offset point) {
    final Offset pivot = _leafPivots[index];
    return _rotateAround(point, pivot, leafDegrees[index]) +
        Offset(dx * _leafReach(pivot), 0);
  }

  void applyHead(Canvas canvas, {double spinDegrees = 0}) {
    canvas
      ..translate(dx + _headPivot.dx, dy + _headPivot.dy)
      ..rotate(headDegrees * math.pi / 180)
      ..translate(-_headPivot.dx, -_headPivot.dy)
      ..translate(openingCoreCentre.dx, openingCoreCentre.dy)
      ..rotate(spinDegrees * math.pi / 180)
      ..translate(-openingCoreCentre.dx, -openingCoreCentre.dy);
  }

  void applyLeaf(Canvas canvas, int index) {
    final Offset pivot = _leafPivots[index];
    canvas
      ..translate(dx * _leafReach(pivot) + pivot.dx, pivot.dy)
      ..rotate(leafDegrees[index] * math.pi / 180)
      ..translate(-pivot.dx, -pivot.dy);
  }
}

double _leafReach(Offset pivot) =>
    math.pow((_stemFoot - pivot.dy) / _leafReachSpan, 2).toDouble();

Offset _rotateAround(Offset point, Offset pivot, double degrees) {
  final double radians = degrees * math.pi / 180;
  final Offset d = point - pivot;
  return pivot +
      Offset(
        d.dx * math.cos(radians) - d.dy * math.sin(radians),
        d.dx * math.sin(radians) + d.dy * math.cos(radians),
      );
}
