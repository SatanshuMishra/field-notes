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
import 'meadow_engine_fill_test.dart' show MeadowFillCanvas;

const Size _box = Size(1920, 1080);
const double _fillLimit = 4.18;
const int _memoryLimit = 37500000;

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  53.55,
  -113.4667,
);
final SkyScene _midnight = skySceneAt(
  DateTime.utc(2026, 9, 29, 6),
  53.55,
  -113.4667,
);

void main() {
  test('the hand-drawn engine keeps the fill and memory limits', () async {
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
      handDrawn: true,
    );
    addTearDown(engine.dispose);
    engine.buildAll();
    MeadowFrame frame(SkyScene sky) => MeadowFrame(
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
      growthPoint: year.limit,
      mode: MeadowSceneMode.full,
    );
    void paint(SkyScene sky) {
      final PictureRecorder recorder = PictureRecorder();
      engine.paint(Canvas(recorder), _box, frame(sky));
      final Picture picture = recorder.endRecording();
      picture.toImageSync(_box.width.round(), _box.height.round()).dispose();
      picture.dispose();
    }

    final MeadowFillCanvas canvas = MeadowFillCanvas(_box);
    engine.paint(canvas, _box, frame(_noon));
    final double screens = await canvas.screens();
    final int held = engine.heldBytes;
    final int images = engine.imagesMade;
    paint(_noon);
    paint(_midnight);

    expect(engine.handDrawn, isTrue);
    expect(screens, lessThanOrEqualTo(_fillLimit), reason: '$screens screens');
    expect(engine.imagesMade, images);
    expect(held, lessThanOrEqualTo(_memoryLimit), reason: '$held bytes');
  }, timeout: Timeout.none);
}
