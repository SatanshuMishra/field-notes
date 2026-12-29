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
import 'package:flutter/rendering.dart' hide Gradient;
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_stage_harness.dart';
import 'support/meadow_fill_canvas.dart';

const double _latitude = 53.55;
const double _longitude = -113.4667;

typedef _Window = ({Size box, double ratio, TargetPlatform platform});

const _Window _desktop1080 = (
  box: Size(1920, 1080),
  ratio: 1,
  platform: TargetPlatform.macOS,
);
const _Window _desktop4k = (
  box: Size(3840, 2160),
  ratio: 1,
  platform: TargetPlatform.macOS,
);
const _Window _phone = (
  box: Size(360, 800),
  ratio: 3,
  platform: TargetPlatform.android,
);

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  _latitude,
  _longitude,
);
final SkyScene _midnight = skySceneAt(
  DateTime.utc(2026, 9, 29, 6),
  _latitude,
  _longitude,
);

Future<double> _fillOf(
  MeadowPrograms programs,
  _Window window,
  SkyScene sky,
) async {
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
  try {
    final MeadowFillCanvas canvas = MeadowFillCanvas(window.box * window.ratio);
    canvas.scale(window.ratio);
    engine.paint(
      canvas,
      window.box,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: sky,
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
    return await canvas.screens();
  } finally {
    engine.dispose();
  }
}

void main() {
  test(
    'a frame fills at most half of what the meadow filled before the rebuild',
    () async {
      final MeadowPrograms programs = await MeadowPrograms.load();
      final List<(String, _Window, SkyScene, double)> cases =
          <(String, _Window, SkyScene, double)>[
            ('desktop_1080 noon', _desktop1080, _noon, 4.18),
            ('desktop_4k noon', _desktop4k, _noon, 4.14),
            ('desktop_4k midnight', _desktop4k, _midnight, 4.90),
            ('phone noon', _phone, _noon, 3.73),
          ];
      for (final (String name, _Window window, SkyScene sky, double limit)
          in cases) {
        final double screens = await _fillOf(programs, window, sky);
        printOnFailure('$name fills ${screens.toStringAsFixed(3)} screens');
        expect(screens, lessThanOrEqualTo(limit), reason: name);
      }
    },
    timeout: Timeout.none,
  );
}
