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

int _furthestApart(Uint8List a, Uint8List b) {
  int furthest = 0;
  for (int i = 0; i < a.length; i++) {
    furthest = math.max(furthest, (a[i] - b[i]).abs());
  }
  return furthest;
}

Future<MeadowProgram> _withLeftovers(String asset, int vectors) async {
  final FragmentProgram program = await FragmentProgram.fromAsset(asset);
  return MeadowProgram(() {
    final FragmentShader shader = program.fragmentShader();
    for (int i = 0; i < vectors * 4; i++) {
      shader.setFloat(i, double.nan);
    }
    return shader;
  }, vectors: vectors);
}

void main() {
  test(
    'a shader that starts with leftover memory draws the same meadow',
    () async {
      final MeadowPrograms leftovers = MeadowPrograms(
        sky: await _withLeftovers(meadowSkyAsset, meadowSkyVectors),
        land: await _withLeftovers(meadowLandAsset, meadowLandVectors),
        falls: await _withLeftovers(meadowFallsAsset, meadowFallsVectors),
        light: await _withLeftovers(meadowLightAsset, meadowLightVectors),
        reflection: await _withLeftovers(
          meadowReflectionAsset,
          meadowReflectionVectors,
        ),
        clouds: await _withLeftovers(meadowCloudsAsset, meadowCloudsVectors),
        rays: await _withLeftovers(meadowRaysAsset, meadowRaysVectors),
      );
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
      MeadowEngine open(MeadowPrograms programs) => MeadowEngine(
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
      Future<Uint8List> draw(MeadowEngine engine, Season season) async {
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
            viewport: MeadowViewport.resolve(
              box: _box,
              cover: true,
              focusX: terrain.sky.focusX,
            ),
            time: 3,
            animate: true,
            growthPoint: year.limit,
            mode: MeadowSceneMode.full,
            season: SeasonMoment.settled(season),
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

      final MeadowEngine clean = open(await MeadowPrograms.load());
      addTearDown(clean.dispose);
      final MeadowEngine dirty = open(leftovers);
      addTearDown(dirty.dispose);
      for (final Season season in Season.values) {
        expect(
          _furthestApart(await draw(dirty, season), await draw(clean, season)),
          lessThanOrEqualTo(_furthest),
          reason: season.name,
        );
      }
    },
    timeout: Timeout.none,
  );
}
