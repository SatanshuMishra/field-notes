import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

const int _year = 2026;
const double _noLakeAbove = 400;

const List<int> _keysWhoseLipPassedTheLake = <int>[
  2314754706,
  2268517398,
  57850301,
  449473164,
  1928380215,
  1623519874,
  1110186811,
];

MeadowYear _meadowYear() => MeadowYear.build(
  days: const <Day>[],
  entryCounts: const <String, int>{},
  year: _year,
  today: DateTime(_year + 1, 3, 1),
);

void _expectFallsMeetTheLake(MeadowTerrain terrain, String meadow) {
  final MeadowWater water = terrain.water;
  for (final MeadowFall fall in terrain.mountains.falls) {
    expect(
      water.lakeTopAt(fall.lipX),
      lessThan(_noLakeAbove),
      reason: '$meadow lip ${fall.lipX} is past the lake',
    );
    expect(
      water.lakeTopAt(fall.footX),
      lessThan(_noLakeAbove),
      reason: '$meadow foot ${fall.footX} is past the lake',
    );
    expect(fall.base, water.lakeTopAt(fall.lipX) + 1, reason: meadow);
    expect(fall.base, lessThan(meadowWorldHeight), reason: meadow);
    expect(fall.lip.dx, fall.lipX, reason: meadow);
    expect(fall.stream.last.dx, closeTo(fall.lipX, 1e-9), reason: meadow);
    expect(fall.stream.last.dy, closeTo(fall.lip.dy, 1e-9), reason: meadow);
    expect(fall.top, fall.lip.dy, reason: meadow);
    expect(fall.top, lessThan(fall.base), reason: meadow);
  }
}

void main() {
  test('a fall whose lip would pass the end of the lake still meets it', () {
    final MeadowYear year = _meadowYear();
    for (final int key in _keysWhoseLipPassedTheLake) {
      _expectFallsMeetTheLake(
        buildMeadowTerrain(seed: meadowSeed(key, _year), year: year),
        'key $key',
      );
    }
  });

  test('every fall of two hundred meadows meets the lake', () {
    final MeadowYear year = _meadowYear();
    for (int key = 1; key <= 200; key++) {
      _expectFallsMeetTheLake(
        buildMeadowTerrain(seed: meadowSeed(key * 7919, _year), year: year),
        'key ${key * 7919}',
      );
    }
  });
}
