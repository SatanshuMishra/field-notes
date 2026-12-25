import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_scene_density.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';

Future<ui.Image> meadowStill({
  required MeadowYear year,
  required int seed,
  required SkyScene sky,
  required bool morning,
  required ui.Size box,
  required double devicePixelRatio,
  required TargetPlatform platform,
  int? growthPoint,
  SeasonMoment season = const SeasonMoment.settled(Season.summer),
  bool handDrawn = false,
}) async {
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  final MeadowPlants plants = buildMeadowPlants(
    seed: seed,
    year: year,
    terrain: terrain,
  );
  final List<MeadowGrassBand> grass = buildMeadowGrass(
    seed: seed,
    terrain: terrain,
  );
  final MeadowViewport viewport = MeadowViewport.resolve(
    box: box,
    cover: true,
    focusX: terrain.sky.focusX,
  );
  final MeadowEngine engine = MeadowEngine(
    terrain: terrain,
    plants: plants,
    grass: grass,
    density: meadowSceneDensity(
      box: box,
      devicePixelRatio: devicePixelRatio,
      cover: true,
      platform: platform,
    ),
    programs: await MeadowPrograms.load(),
    handDrawn: handDrawn,
  );
  try {
    engine.buildAll();
    return await _drawn(
      engine,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: sky,
          morning: morning,
          heavyShare: year.heavyShare,
        ),
        viewport: viewport,
        time: 0,
        animate: false,
        growthPoint: growthPoint ?? year.limit,
        mode: MeadowSceneMode.full,
        season: season,
      ),
      box,
      devicePixelRatio,
    );
  } finally {
    engine.dispose();
  }
}

Future<ui.Image> _drawn(
  MeadowEngine engine,
  MeadowFrame frame,
  ui.Size box,
  double devicePixelRatio,
) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final ui.Canvas canvas = ui.Canvas(recorder)..scale(devicePixelRatio);
  engine.paint(canvas, box, frame);
  final ui.Picture picture = recorder.endRecording();
  try {
    return await picture.toImage(
      (box.width * devicePixelRatio).round(),
      (box.height * devicePixelRatio).round(),
    );
  } finally {
    picture.dispose();
  }
}
