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
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';
import '../features/garden/support/meadow_stage_harness.dart';

const Size _box = Size(1920, 1080);
const int _skyRows = 300;
const double _inkedAbove = 6;
const double _boardMedian = 13.8;
const double _boardDarkest = 70.9;
const double _allowance = 10;

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  53.55,
  -113.4667,
);

Future<Uint8List> _frameOf({required bool handDrawn}) async {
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
    handDrawn: handDrawn,
  );
  try {
    engine.buildAll();
    final PictureRecorder recorder = PictureRecorder();
    engine.paint(
      Canvas(recorder),
      _box,
      MeadowFrame(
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
        time: 0,
        animate: false,
        growthPoint: year.limit,
        mode: MeadowSceneMode.full,
      ),
    );
    final Picture picture = recorder.endRecording();
    final Image image = await picture.toImage(
      _box.width.round(),
      _box.height.round(),
    );
    picture.dispose();
    try {
      return await rgbaOf(image);
    } finally {
      image.dispose();
    }
  } finally {
    engine.dispose();
  }
}

double _luma(Uint8List rgba, int i) =>
    0.299 * rgba[i] + 0.587 * rgba[i + 1] + 0.114 * rgba[i + 2];

double _shareOf(List<double> sorted, double share) =>
    sorted[math.min(sorted.length - 1, (sorted.length * share).floor())];

void main() {
  test('the ink around clouds and ridges is as light as the approved board draws it', () async {
    final Uint8List plain = await _frameOf(handDrawn: false);
    final Uint8List drawn = await _frameOf(handDrawn: true);
    final int end = _skyRows * _box.width.round() * 4;
    final List<double> darkening = <double>[
      for (int i = 0; i < end; i += 4)
        if (_luma(plain, i) - _luma(drawn, i) > _inkedAbove)
          _luma(plain, i) - _luma(drawn, i),
    ]..sort();
    final double median = _shareOf(darkening, 0.5);
    final double darkest = _shareOf(darkening, 0.99);
    final String seen =
        'inked ${darkening.length}, median ${median.toStringAsFixed(1)}, '
        'darkest ${darkest.toStringAsFixed(1)}';
    expect(darkening.length, greaterThan(5000), reason: seen);
    expect(median, lessThanOrEqualTo(_boardMedian + _allowance), reason: seen);
    expect(
      darkest,
      lessThanOrEqualTo(_boardDarkest + _allowance),
      reason: seen,
    );
  }, timeout: Timeout.none);
}
