import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_snow_rim.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/meadow_stage_harness.dart';

const double _depth = 2;

MeadowSnowEdge _box(Rect rect) => MeadowSnowEdge(
  <Offset>[rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft],
  closed: true,
  solid: true,
);

List<(Offset, Offset)> _strips(MeadowSnowRim rim) => <(Offset, Offset)>[
  for (int i = 0; i < rim.indices.length; i += 6)
    (_at(rim, rim.indices[i + 1]), _at(rim, rim.indices[i + 2])),
];

Offset _at(MeadowSnowRim rim, int corner) =>
    Offset(rim.places[corner * 2], rim.places[corner * 2 + 1]);

void main() {
  test('snow rests on the top edge alone, whichever way it was drawn', () {
    final MeadowSnowEdge box = _box(const Rect.fromLTWH(0, 10, 20, 30));
    final MeadowSnowEdge turned = MeadowSnowEdge(
      box.points.reversed.toList(),
      closed: true,
    );
    for (final MeadowSnowEdge edge in <MeadowSnowEdge>[box, turned]) {
      final List<(Offset, Offset)> strips = _strips(
        MeadowSnowRim.over(<MeadowSnowEdge>[edge], depth: _depth),
      );
      expect(strips, hasLength(1));
      expect(
        <Offset>{strips.single.$1, strips.single.$2},
        <Offset>{const Offset(0, 10), const Offset(20, 10)},
      );
    }
  });

  test('an edge hidden behind another shape carries no snow', () {
    final MeadowSnowRim rim = MeadowSnowRim.over(<MeadowSnowEdge>[
      _box(const Rect.fromLTWH(0, 0, 40, 40)),
      _box(const Rect.fromLTWH(10, 20, 10, 10)),
    ], depth: _depth);
    expect(_strips(rim), hasLength(1));
    expect(rim.inside, const Offset(20, 20));
  });

  test('every bloom of a year carries snow', () {
    final MeadowYear year = meadowLeapYear();
    final int seed = meadowSeed(meadowStageKey, 2028);
    final MeadowPlants plants = buildMeadowPlants(
      seed: seed,
      year: year,
      terrain: buildMeadowTerrain(seed: seed, year: year),
    );
    for (final MeadowPlant plant in plants.plants) {
      final MeadowSnowRim rim = MeadowSnowRim.over(
        meadowPlantEdges(plant.art),
        depth: meadowBloomSnowDepth,
      );
      expect(rim.isEmpty, isFalse, reason: 'day ${plant.dayIndex}');
      expect(rim.inside, isNotNull, reason: 'day ${plant.dayIndex}');
    }
  });
}
