@Tags(<String>['golden'])
library;

import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/meadow_pixels.dart';
import '../support/meadow_stage_harness.dart';

void main() {
  setUp(() => debugMeadowReflectionDetail = 1);

  testWidgets(
    'the lake and waterfall the engine draws match their references',
    (WidgetTester tester) async {
      final MeadowYear year = meadowPixelsLeapYear();
      final int seed = meadowSeed(20280229, meadowPixelsYear);
      final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
      final MeadowEngine engine = (await tester.runAsync(
        () => meadowWholeLandEngine(terrain, year, seed),
      ))!;
      addTearDown(engine.dispose);
      for (final MapEntry<String, MeadowPalette> entry in meadowPixelsPalettes(
        year,
      ).entries) {
        final Image lake = meadowEngineCrop(
          engine,
          entry.value,
          year,
          meadowLakeBounds(terrain),
        );
        final Image fall = meadowEngineCrop(
          engine,
          entry.value,
          year,
          meadowFallBounds(terrain),
        );
        addTearDown(lake.dispose);
        addTearDown(fall.dispose);
        await expectLater(
          lake,
          matchesGoldenFile('goldens/meadow_lake_${entry.key}.png'),
        );
        await expectLater(
          fall,
          matchesGoldenFile('goldens/meadow_fall_${entry.key}.png'),
        );
      }
    },
  );
}
