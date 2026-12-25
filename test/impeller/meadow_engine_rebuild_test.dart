import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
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

const Size _box = Size(1920, 1080);

void _paintOnce(
  MeadowEngine engine,
  MeadowTerrain terrain,
  MeadowYear year, {
  required SkyScene sky,
  required int growthPoint,
}) {
  final PictureRecorder recorder = PictureRecorder();
  engine.paint(
    Canvas(recorder),
    _box,
    MeadowFrame(
      palette: MeadowPalette.from(
        sky: sky,
        morning: false,
        heavyShare: year.heavyShare,
      ),
      viewport: MeadowViewport.resolve(
        box: _box,
        cover: true,
        focusX: terrain.sky.focusX,
      ),
      time: 0,
      animate: false,
      growthPoint: growthPoint,
      mode: MeadowSceneMode.full,
    ),
  );
  final Picture picture = recorder.endRecording();
  final Image painted = picture.toImageSync(
    _box.width.round(),
    _box.height.round(),
  );
  painted.dispose();
  picture.dispose();
}

SkyScene _hour(int hour) =>
    skySceneAt(DateTime.utc(2026, 9, 28, hour), 53.55, -113.4667);

void main() {
  test(
    'painting every hour of a day and a year of growth creates no image',
    () async {
      final MeadowPrograms programs = await MeadowPrograms.load();
      final MeadowYear year = meadowLeapYear();
      final int seed = meadowSeed(meadowStageKey, 2028);
      final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
      final MeadowEngine engine = MeadowEngine(
        terrain: terrain,
        plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
        grass: buildMeadowGrass(seed: seed, terrain: terrain),
        density: meadowSceneDensity(
          box: _box,
          devicePixelRatio: 1,
          cover: true,
          platform: TargetPlatform.macOS,
        ),
        programs: programs,
      )..buildAll();
      addTearDown(engine.dispose);
      _paintOnce(engine, terrain, year, sky: _hour(0), growthPoint: year.limit);
      final int imagesMade = engine.imagesMade;
      final int heldBytes = engine.heldBytes;
      expect(imagesMade, greaterThan(0));
      for (int hour = 0; hour < 24; hour++) {
        _paintOnce(
          engine,
          terrain,
          year,
          sky: _hour(hour),
          growthPoint: year.limit,
        );
        expect(engine.imagesMade, imagesMade, reason: 'hour $hour');
        expect(engine.heldBytes, heldBytes, reason: 'hour $hour');
      }
      for (final int growthPoint in <int>[0, year.limit ~/ 2, year.limit]) {
        _paintOnce(
          engine,
          terrain,
          year,
          sky: _hour(18),
          growthPoint: growthPoint,
        );
        expect(engine.imagesMade, imagesMade, reason: 'growth $growthPoint');
        expect(engine.heldBytes, heldBytes, reason: 'growth $growthPoint');
      }
    },
    timeout: Timeout.none,
  );
}
