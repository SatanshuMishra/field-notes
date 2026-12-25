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

import '../features/garden/support/meadow_stage_harness.dart';
import 'meadow_engine_fill_test.dart' show MeadowFillCanvas;

const Size _box = Size(1920, 1080);
const double _winterFillLimit = 4.18;

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  53.55,
  -113.4667,
);

void main() {
  test(
    'a change of season creates no image and winter fills no more than summer '
    'may',
    () async {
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
        programs: await MeadowPrograms.load(),
      );
      addTearDown(engine.dispose);
      engine.buildAll();
      MeadowFrame frame(
        SeasonMoment season, {
        bool animate = false,
        double time = 0,
      }) => MeadowFrame(
        palette: MeadowPalette.from(
          sky: _noon,
          morning: false,
          heavyShare: year.heavyShare,
        ),
        viewport: MeadowViewport.resolve(
          box: _box,
          cover: true,
          focusX: terrain.sky.focusX,
        ),
        time: time,
        animate: animate,
        growthPoint: year.limit,
        mode: MeadowSceneMode.full,
        season: season,
      );
      void paint(MeadowFrame shown) {
        final PictureRecorder recorder = PictureRecorder();
        engine.paint(Canvas(recorder), _box, shown);
        final Picture picture = recorder.endRecording();
        picture.toImageSync(_box.width.round(), _box.height.round()).dispose();
        picture.dispose();
      }

      paint(frame(const SeasonMoment.settled(Season.summer)));
      final int images = engine.imagesMade;
      final int bytes = engine.heldBytes;
      for (final SeasonMoment season in <SeasonMoment>[
        for (final Season settled in Season.values)
          SeasonMoment.settled(settled),
        for (int k = 0; k <= 21; k++)
          SeasonMoment(
            season: Season.autumn,
            next: Season.winter,
            turn: k / 21,
          ),
      ]) {
        paint(frame(season));
        expect(engine.imagesMade, images, reason: '$season');
        expect(engine.heldBytes, bytes, reason: '$season');
      }

      final MeadowFillCanvas canvas = MeadowFillCanvas(_box);
      engine.paint(
        canvas,
        _box,
        frame(
          const SeasonMoment.settled(Season.winter),
          animate: true,
          time: 5,
        ),
      );
      final double screens = await canvas.screens();
      printOnFailure('winter fills ${screens.toStringAsFixed(3)} screens');
      expect(screens, lessThanOrEqualTo(_winterFillLimit));
    },
    timeout: Timeout.none,
  );
}
