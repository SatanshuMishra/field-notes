import 'dart:io';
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

import '../features/garden/support/meadow_pixels.dart';
import '../features/garden/support/meadow_stage_harness.dart';

const double _latitude = 53.55;
const double _longitude = -113.4667;

typedef _Window = ({Size box, double ratio, TargetPlatform platform});

const Map<String, _Window> _windows = <String, _Window>{
  'desktop_1080': (
    box: Size(1920, 1080),
    ratio: 1,
    platform: TargetPlatform.macOS,
  ),
  'desktop_4k': (
    box: Size(3840, 2160),
    ratio: 1,
    platform: TargetPlatform.macOS,
  ),
  'phone': (box: Size(360, 800), ratio: 3, platform: TargetPlatform.android),
};

final Map<String, SkyScene> _times = <String, SkyScene>{
  'noon': skySceneAt(DateTime.utc(2026, 9, 28, 18), _latitude, _longitude),
  'dusk': skySceneAt(DateTime.utc(2026, 9, 29, 1), _latitude, _longitude),
  'midnight': skySceneAt(DateTime.utc(2026, 9, 29, 6), _latitude, _longitude),
};

Future<Image> _decoded(Uint8List bytes) async {
  final Codec codec = await instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

Image _painted(
  MeadowEngine engine,
  MeadowTerrain terrain,
  MeadowYear year,
  SkyScene sky,
  _Window window,
) {
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder)..scale(window.ratio);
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
  final Picture picture = recorder.endRecording();
  try {
    return picture.toImageSync(
      (window.box.width * window.ratio).round(),
      (window.box.height * window.ratio).round(),
    );
  } finally {
    picture.dispose();
  }
}

void main() {
  test('the engine matches the nine reference renders', () async {
    if (!ImageFilter.isShaderFilterSupported) {
      markTestSkipped('Impeller references');
      return;
    }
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
    final MeadowPrograms programs = await MeadowPrograms.load();
    for (final MapEntry<String, _Window> window in _windows.entries) {
      final MeadowEngine engine = MeadowEngine(
        terrain: terrain,
        plants: plants,
        grass: grass,
        density: meadowSceneDensity(
          box: window.value.box,
          devicePixelRatio: window.value.ratio,
          cover: true,
          platform: window.value.platform,
        ),
        programs: programs,
      )..buildAll();
      try {
        for (final MapEntry<String, SkyScene> time in _times.entries) {
          final String name = 'meadow_${time.key}_${window.key}';
          final File reference = File('test/impeller/references/$name.png');
          expect(
            reference.existsSync(),
            isTrue,
            reason: 'the reference ${reference.path} is missing',
          );
          final Image painted = _painted(
            engine,
            terrain,
            year,
            time.value,
            window.value,
          );
          final Image expected = await _decoded(reference.readAsBytesSync());
          try {
            expect(
              (painted.width, painted.height),
              (expected.width, expected.height),
              reason: name,
            );
            final List<int> worst = sortedPixelDifferences(
              await rgbaOf(painted),
              await rgbaOf(expected),
            );
            final int median = percentileOf(worst, 0.5);
            final int nearlyAll = percentileOf(worst, 0.995);
            printOnFailure('$name median $median p99.5 $nearlyAll');
            expect(median, lessThanOrEqualTo(1), reason: name);
            expect(nearlyAll, lessThanOrEqualTo(6), reason: name);
          } finally {
            painted.dispose();
            expected.dispose();
          }
        }
      } finally {
        engine.dispose();
      }
    }
  }, timeout: Timeout.none);
}
