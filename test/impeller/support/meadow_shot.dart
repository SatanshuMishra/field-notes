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
import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/garden/support/meadow_stage_harness.dart';

SkyScene meadowHour(int hour) =>
    skySceneAt(DateTime.utc(2026, 9, 28, hour), 53.55, -113.4667);

class MeadowShot {
  MeadowShot._(this.engine, this.terrain, this.year, this.viewport, this.box);

  static Future<MeadowShot> open(Size box, {int key = 2028}) async {
    final MeadowYear year = meadowLeapYear();
    final int seed = meadowSeed(meadowStageKey, key);
    final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
    final MeadowEngine engine = MeadowEngine(
      terrain: terrain,
      plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
      grass: buildMeadowGrass(seed: seed, terrain: terrain),
      density: meadowSceneDensity(
        box: box,
        devicePixelRatio: 1,
        cover: true,
        platform: TargetPlatform.macOS,
      ),
      programs: await MeadowPrograms.load(),
      handDrawn: true,
    )..buildAll();
    addTearDown(engine.dispose);
    return MeadowShot._(
      engine,
      terrain,
      year,
      MeadowViewport.resolve(box: box, cover: true, focusX: terrain.sky.focusX),
      box,
    );
  }

  final MeadowEngine engine;
  final MeadowTerrain terrain;
  final MeadowYear year;
  final MeadowViewport viewport;
  final Size box;

  Future<Uint8List> take({
    int hour = 18,
    double time = 0,
    int growthPoint = 0,
    SeasonMoment season = const SeasonMoment.settled(Season.summer),
  }) async {
    final PictureRecorder recorder = PictureRecorder();
    engine.paint(
      Canvas(recorder),
      box,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: meadowHour(hour),
          morning: false,
          heavyShare: year.heavyShare,
        ),
        viewport: viewport,
        time: time,
        animate: time > 0,
        growthPoint: growthPoint,
        mode: MeadowSceneMode.full,
        season: season,
      ),
    );
    final Picture picture = recorder.endRecording();
    final Image image = picture.toImageSync(
      box.width.round(),
      box.height.round(),
    );
    final Uint8List pixels = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    picture.dispose();
    return pixels;
  }
}
