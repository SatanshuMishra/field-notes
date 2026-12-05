import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

const int _year = 2026;
const int _keyWhoseLipSlidBelowTheForest = 2230565346;

MeadowYear _meadowYear() => MeadowYear.build(
  days: const <Day>[],
  entryCounts: const <String, int>{},
  year: _year,
  today: DateTime(_year + 1, 3, 1),
);

Iterable<Offset> _pointsOf(MeadowShape shape) sync* {
  final MeadowGeometry geometry = shape.geometry;
  if (geometry is MeadowOutline) {
    for (final MeadowSegment segment in geometry.segments) {
      yield segment.to;
      if (segment.control1 case final Offset c) {
        yield c;
      }
      if (segment.control2 case final Offset c) {
        yield c;
      }
    }
  }
}

bool _finite(Offset p) => p.dx.isFinite && p.dy.isFinite;

void _expectEveryFallDropsThroughItsCleft(
  MeadowTerrain terrain,
  String meadow,
) {
  for (final MeadowFall fall in terrain.mountains.falls) {
    expect(
      fall.gorgeTop,
      greaterThanOrEqualTo(fall.top),
      reason: '$meadow cleft ${fall.gorgeTop} starts above lip ${fall.top}',
    );
    expect(fall.gorge, isNotEmpty, reason: '$meadow has no cleft');
    for (final MeadowShape shape in <MeadowShape>[
      ...fall.gorge,
      fall.alcove,
      for (final MeadowStreak streak in fall.streaks) streak.shape,
    ]) {
      expect(
        _pointsOf(shape).every(_finite),
        isTrue,
        reason: '$meadow paints an outline with a point that is not a number',
      );
    }
    expect(
      <Offset>[...fall.sheet, ...fall.gloss].every(_finite),
      isTrue,
      reason: '$meadow sheet has a point that is not a number',
    );
    expect(fall.gapHalf.isFinite, isTrue, reason: meadow);
  }
}

void main() {
  test('a lip slid beside the lake still falls through its cleft', () {
    final MeadowTerrain terrain = buildMeadowTerrain(
      seed: meadowSeed(_keyWhoseLipSlidBelowTheForest, _year),
      year: _meadowYear(),
    );
    _expectEveryFallDropsThroughItsCleft(
      terrain,
      'key $_keyWhoseLipSlidBelowTheForest',
    );
    for (final MeadowFall fall in terrain.mountains.falls) {
      expect(fall.top, greaterThan(fall.source.dy));
      expect(fall.top, lessThan(fall.gorgeTop));
    }
  });

  test('every fall of four hundred meadows falls through its cleft', () {
    final MeadowYear year = _meadowYear();
    for (int key = 1; key <= 400; key++) {
      _expectEveryFallDropsThroughItsCleft(
        buildMeadowTerrain(seed: meadowSeed(key * 104729, _year), year: year),
        'key ${key * 104729}',
      );
    }
  });
}
