import 'dart:math' as math;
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

const Size _box = Size(1280, 720);
const int _furthest = 2;

typedef _Moment = ({
  String name,
  DateTime at,
  SeasonMoment season,
  double time,
});

final List<_Moment> _moments = <_Moment>[
  (
    name: 'a winter noon',
    at: DateTime.utc(2026, 9, 28, 18),
    season: const SeasonMoment.settled(Season.winter),
    time: 3,
  ),
  (
    name: 'the same noon seconds later',
    at: DateTime.utc(2026, 9, 28, 18),
    season: const SeasonMoment.settled(Season.winter),
    time: 11,
  ),
  (
    name: 'that evening',
    at: DateTime.utc(2026, 9, 29, 0),
    season: const SeasonMoment.settled(Season.winter),
    time: 14,
  ),
  (
    name: 'autumn turning to winter',
    at: DateTime.utc(2026, 9, 29, 0),
    season: const SeasonMoment(
      season: Season.autumn,
      next: Season.winter,
      turn: 0.35,
    ),
    time: 15,
  ),
  (
    name: 'the turn further on',
    at: DateTime.utc(2026, 9, 29, 0),
    season: const SeasonMoment(
      season: Season.autumn,
      next: Season.winter,
      turn: 0.6,
    ),
    time: 16,
  ),
  (
    name: 'a summer midnight',
    at: DateTime.utc(2026, 9, 29, 6),
    season: const SeasonMoment.settled(Season.summer),
    time: 18,
  ),
  (
    name: 'a summer noon',
    at: DateTime.utc(2026, 9, 28, 18),
    season: const SeasonMoment.settled(Season.summer),
    time: 21,
  ),
];

int _furthestApart(Uint8List a, Uint8List b) {
  int furthest = 0;
  for (int i = 0; i < a.length; i++) {
    furthest = math.max(furthest, (a[i] - b[i]).abs());
  }
  return furthest;
}

void main() {
  test(
    'a meadow drawn before draws the next moment as a new one would',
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
      MeadowEngine open() => MeadowEngine(
        terrain: terrain,
        plants: plants,
        grass: grass,
        density: meadowSceneDensity(
          box: _box,
          devicePixelRatio: 1,
          cover: true,
          platform: TargetPlatform.macOS,
        ),
        programs: programs,
        handDrawn: true,
      )..buildAll();
      Future<Uint8List> draw(MeadowEngine engine, _Moment moment) async {
        final PictureRecorder recorder = PictureRecorder();
        engine.paint(
          Canvas(recorder),
          _box,
          MeadowFrame(
            palette: MeadowPalette.from(
              sky: skySceneAt(moment.at, 53.55, -113.4667),
              morning: false,
              heavyShare: year.heavyShare,
            ),
            viewport: MeadowViewport.resolve(
              box: _box,
              cover: true,
              focusX: terrain.sky.focusX,
            ),
            time: moment.time,
            animate: true,
            growthPoint: year.limit,
            mode: MeadowSceneMode.full,
            season: moment.season,
            heaviest: year.heaviest,
          ),
        );
        final Picture picture = recorder.endRecording();
        final Image image = picture.toImageSync(
          _box.width.round(),
          _box.height.round(),
        );
        final ByteData pixels = (await image.toByteData())!;
        image.dispose();
        picture.dispose();
        return pixels.buffer.asUint8List();
      }

      final MeadowEngine used = open();
      addTearDown(used.dispose);
      for (final _Moment moment in _moments) {
        final MeadowEngine fresh = open();
        final Uint8List expected = await draw(fresh, moment);
        fresh.dispose();
        expect(
          _furthestApart(await draw(used, moment), expected),
          lessThanOrEqualTo(_furthest),
          reason: moment.name,
        );
      }
    },
    timeout: Timeout.none,
  );
}
