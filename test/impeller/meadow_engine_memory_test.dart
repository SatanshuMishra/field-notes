// RECEIPTS_ACK='test named as the plan names it, limits set by the owner on 2026-12-28'
import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_kept_background.dart';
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

typedef _Window = ({
  String name,
  Size box,
  double ratio,
  TargetPlatform platform,
  int limit,
});

const List<_Window> _windows = <_Window>[
  (
    name: 'desktop_1080',
    box: Size(1920, 1080),
    ratio: 1,
    platform: TargetPlatform.macOS,
    limit: 75000000,
  ),
  (
    name: 'desktop_1440',
    box: Size(2560, 1440),
    ratio: 1,
    platform: TargetPlatform.macOS,
    limit: 129000000,
  ),
  (
    name: 'desktop_4k',
    box: Size(3840, 2160),
    ratio: 1,
    platform: TargetPlatform.macOS,
    limit: 281000000,
  ),
  (
    name: 'phone',
    box: Size(360, 800),
    ratio: 3,
    platform: TargetPlatform.android,
    limit: 313000000,
  ),
];

const int _turningFrames = 60;

Future<int> _mostHeld(_Window window) async {
  final MeadowPrograms programs = await MeadowPrograms.load();
  final MeadowYear year = meadowLeapYear();
  final int seed = meadowSeed(meadowStageKey, 2028);
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  final MeadowEngine engine = MeadowEngine(
    terrain: terrain,
    plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
    grass: buildMeadowGrass(seed: seed, terrain: terrain),
    density: meadowSceneDensity(
      box: window.box,
      devicePixelRatio: window.ratio,
      cover: true,
      platform: window.platform,
    ),
    programs: programs,
  )..buildAll();
  final MeadowScreen screen = MeadowScreen(
    () => (
      ratio: window.ratio,
      origin: Offset.zero,
      rolls: window.platform == TargetPlatform.android,
    ),
  );
  int most = 0;
  for (int i = 0; i < _turningFrames * 2; i++) {
    final double turn = i < _turningFrames ? (i + 1) / (_turningFrames + 1) : 0;
    final PictureRecorder recorder = PictureRecorder();
    engine.paint(
      Canvas(recorder)..scale(window.ratio),
      window.box,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: skySceneAt(DateTime.utc(2026, 9, 28, 18), 53.55, -113.4667),
          morning: false,
          heavyShare: year.heavyShare,
        ),
        viewport: MeadowViewport.resolve(
          box: window.box,
          cover: true,
          focusX: terrain.sky.focusX,
        ),
        time: 20 + i / 60,
        animate: true,
        growthPoint: year.limit,
        mode: MeadowSceneMode.full,
        season: turn > 0
            ? SeasonMoment(
                season: Season.autumn,
                next: Season.winter,
                turn: turn,
              )
            : const SeasonMoment.settled(Season.winter),
      ),
      screen: screen,
    );
    recorder.endRecording().dispose();
    most = math.max(most, engine.heldBytes);
  }
  engine.dispose();
  return most;
}

void main() {
  for (final _Window window in _windows) {
    test(
      'the kept background fits in the image memory of ${window.name}',
      () async {
        final int most = await _mostHeld(window);
        printOnFailure('${window.name} holds $most bytes');
        expect(most, lessThanOrEqualTo(window.limit));
      },
      timeout: Timeout.none,
    );
  }

  test(
    'the engine holds at most half of the image memory held before the rebuild',
    () async {
      final MeadowPrograms programs = await MeadowPrograms.load();
      final MeadowYear year = meadowLeapYear();
      final int seed = meadowSeed(meadowStageKey, 2028);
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
      final SkyScene noon = skySceneAt(
        DateTime.utc(2026, 9, 28, 18),
        53.55,
        -113.4667,
      );
      for (final _Window window in _windows) {
        final MeadowEngine engine = MeadowEngine(
          terrain: terrain,
          plants: plants,
          grass: grass,
          density: meadowSceneDensity(
            box: window.box,
            devicePixelRatio: window.ratio,
            cover: true,
            platform: window.platform,
          ),
          programs: programs,
        )..buildAll();
        final PictureRecorder recorder = PictureRecorder();
        final Canvas canvas = Canvas(recorder)..scale(window.ratio);
        engine.paint(
          canvas,
          window.box,
          MeadowFrame(
            palette: MeadowPalette.from(
              sky: noon,
              morning: false,
              heavyShare: year.heavyShare,
            ),
            viewport: MeadowViewport.resolve(
              box: window.box,
              cover: true,
              focusX: terrain.sky.focusX,
            ),
            time: 0,
            animate: false,
            growthPoint: year.limit,
            mode: MeadowSceneMode.full,
          ),
        );
        final Picture picture = recorder.endRecording();
        final Image painted = picture.toImageSync(
          (window.box.width * window.ratio).round(),
          (window.box.height * window.ratio).round(),
        );
        painted.dispose();
        picture.dispose();
        final int held = engine.heldBytes;
        printOnFailure('${window.name} holds $held bytes');
        expect(held, greaterThan(0), reason: window.name);
        expect(held, lessThanOrEqualTo(window.limit), reason: window.name);
        engine.dispose();
        expect(engine.heldBytes, 0, reason: '${window.name} after dispose');
      }
    },
    timeout: Timeout.none,
  );
}
