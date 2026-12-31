import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_scene_density.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_stage_harness.dart';

const Size _box = Size(1400, 640);
const int _faintest = 3;

void main() {
  test('the river shows no line where two of its tiles meet', () async {
    final MeadowYear year = meadowLeapYear();
    final int seed = meadowSeed(meadowStageKey, 2028);
    final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
    final List<MeadowGrassBand> grass = buildMeadowGrass(
      seed: seed,
      terrain: terrain,
    );
    final double density = meadowSceneDensity(
      box: _box,
      devicePixelRatio: 1,
      cover: true,
      platform: TargetPlatform.macOS,
    );
    final MeadowEngine engine = MeadowEngine(
      terrain: terrain,
      plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
      grass: grass,
      density: density,
      programs: await MeadowPrograms.load(),
      handDrawn: true,
    )..buildAll();
    addTearDown(engine.dispose);
    final MeadowMasks masks = MeadowMasks(
      terrain: terrain,
      grass: grass,
      density: density,
      handDrawn: true,
    )..buildAll();
    addTearDown(masks.dispose);
    final MeadowViewport viewport = MeadowViewport.resolve(
      box: _box,
      cover: true,
      focusX: terrain.sky.focusX,
    );
    final PictureRecorder recorder = PictureRecorder();
    engine.paint(
      Canvas(recorder),
      _box,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: skySceneAt(DateTime.utc(2026, 9, 28, 18), 53.55, -113.4667),
          morning: false,
          heavyShare: year.heavyShare,
        ),
        viewport: viewport,
        time: 0,
        animate: false,
        growthPoint: 0,
        mode: MeadowSceneMode.full,
      ),
    );
    final Picture picture = recorder.endRecording();
    final int width = _box.width.round();
    final Image image = picture.toImageSync(width, _box.height.round());
    final Uint8List pixels = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
    int green(int x, int y) => pixels[(y * width + x) * 4 + 1];
    final Path water = masks.waterPath;
    for (final MeadowAtlasSlot tile in masks.waterSlots.skip(2)) {
      final double seam = tile.rect.top;
      final List<int> steps = <int>[];
      for (double x = tile.rect.left; x < tile.rect.right; x += 2) {
        if (!water.contains(Offset(x, seam - 4)) ||
            !water.contains(Offset(x, seam + 4))) {
          continue;
        }
        final Offset at = Offset(x, seam) * viewport.scale + viewport.offset;
        final int column = at.dx.round();
        final int row = at.dy.round();
        int furthest = 0;
        for (int y = row - 1; y <= row + 1; y++) {
          final int beside = (green(column, y - 3) + green(column, y + 3)) ~/ 2;
          final int step = (green(column, y) - beside).abs();
          furthest = step > furthest ? step : furthest;
        }
        steps.add(furthest);
      }
      steps.sort();
      expect(steps, isNotEmpty, reason: 'no river at $seam');
      expect(
        steps[steps.length ~/ 2],
        lessThanOrEqualTo(_faintest),
        reason: 'the line at $seam',
      );
    }
  }, timeout: Timeout.none);
}
