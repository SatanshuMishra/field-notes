import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';
import '../features/garden/support/meadow_stage_harness.dart';

const double _edge = 3;
const int _moved = 2;
const int _leastSparkles = 200;
const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);

Path _waterOf(MeadowTerrain terrain) => Path()
  ..addPolygon(terrain.water.lakeOutline, true)
  ..addPolygon(<Offset>[
    ...terrain.water.edgeLeft,
    ...terrain.water.edgeRight.reversed,
  ], true);

Future<Uint8List> _frame(
  MeadowEngine engine,
  MeadowPalette palette,
  MeadowYear year,
) async {
  final Image image = meadowEngineCrop(engine, palette, year, _world);
  try {
    return await rgbaOf(image);
  } finally {
    image.dispose();
  }
}

void main() {
  test('the water marks show only where the water is', () async {
    final MeadowYear year = meadowPixelsLeapYear();
    final int seed = meadowSeed(20280229, meadowPixelsYear);
    final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
    final MeadowEngine engine = await meadowWholeLandEngine(
      terrain,
      year,
      seed,
    );
    addTearDown(engine.dispose);
    final MeadowPalette noon = meadowPixelsPalettes(year)['noon']!;
    expect(noon.glintO, greaterThan(0));
    final Uint8List marked = await _frame(engine, noon, year);
    final Uint8List plain = await _frame(
      engine,
      meadowPaletteWithLight(noon, glintO: 0, flowO: 0),
      year,
    );
    expect(marked.length, plain.length);

    final Path water = _waterOf(terrain);
    final int width = meadowWorldWidth.round();
    int sparkling = 0;
    final List<Offset> offWater = <Offset>[];
    for (int i = 0; i < marked.length; i += 4) {
      int moved = 0;
      for (int channel = 0; channel < 3; channel++) {
        final int delta = (marked[i + channel] - plain[i + channel]).abs();
        moved = delta > moved ? delta : moved;
      }
      if (moved <= _moved) {
        continue;
      }
      sparkling++;
      final int pixel = i ~/ 4;
      final Offset centre = Offset(pixel % width + 0.5, pixel ~/ width + 0.5);
      final bool nearWater = <Offset>[
        Offset.zero,
        const Offset(-_edge, -_edge),
        const Offset(_edge, -_edge),
        const Offset(-_edge, _edge),
        const Offset(_edge, _edge),
      ].any((Offset shift) => water.contains(centre + shift));
      if (!nearWater) {
        offWater.add(centre);
      }
    }
    printOnFailure('sparkling $sparkling off water ${offWater.length}');
    expect(sparkling, greaterThan(_leastSparkles));
    expect(offWater, isEmpty);
  });
}
