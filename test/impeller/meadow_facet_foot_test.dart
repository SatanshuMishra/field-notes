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
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_stage_harness.dart';
import 'support/meadow_shot.dart';

const Size _box = Size(1280, 720);
const int _widest = 38;
const int _apart = 5;
const double _golder = 12;

void main() {
  test('no gold line crosses the mountains where their facets end', () async {
    final int width = _box.width.round();
    final MeadowYear year = meadowLeapYear();
    for (final int key in <int>[2031, 2033, 2043, 2044]) {
      final int seed = meadowSeed(meadowStageKey, key);
      final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
      final MeadowEngine engine = MeadowEngine(
        terrain: terrain,
        plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
        grass: buildMeadowGrass(seed: seed, terrain: terrain),
        density: meadowSceneDensity(
          box: _box,
          devicePixelRatio: 1,
          cover: true,
          platform: TargetPlatform.windows,
        ),
        programs: await MeadowPrograms.load(),
        handDrawn: true,
      )..buildAll();
      addTearDown(engine.dispose);
      final MeadowViewport view = MeadowViewport.resolve(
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
            sky: meadowHour(18),
            morning: false,
            heavyShare: year.heavyShare,
          ),
          viewport: view,
          time: 0,
          animate: false,
          growthPoint: 0,
          mode: MeadowSceneMode.full,
          season: const SeasonMoment.settled(Season.autumn),
        ),
      );
      final Picture picture = recorder.endRecording();
      final Image image = picture.toImageSync(width, _box.height.round());
      final Uint8List pixels = (await image.toByteData())!.buffer.asUint8List();
      image.dispose();
      picture.dispose();
      double gold(int x, int y) {
        final int at = (y * width + x) * 4;
        return (pixels[at] + pixels[at + 1]) / 2 - pixels[at + 2];
      }

      final int foot =
          (terrain.mountains.highFacets.shadeBottom * view.scale +
                  view.offset.dy)
              .floor();
      for (int y = foot - 3; y <= foot + 3; y++) {
        int line = 0;
        for (int x = 0; x < width; x++) {
          line +=
              gold(x, y) - gold(x, y - _apart) > _golder &&
                  gold(x, y) - gold(x, y + _apart) > _golder
              ? 1
              : 0;
        }
        expect(line, lessThanOrEqualTo(_widest), reason: 'seed $key, row $y');
      }
    }
  }, timeout: Timeout.none);
}
