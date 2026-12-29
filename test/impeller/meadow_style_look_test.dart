import 'dart:io';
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
const double _ratio = 1;
const int _changedAbove = 24;
const int _blackBelow = 40;

final SkyScene _noon = skySceneAt(
  DateTime.utc(2026, 9, 28, 18),
  53.55,
  -113.4667,
);

Future<Image> _decoded(Uint8List bytes) async {
  final Codec codec = await instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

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
      devicePixelRatio: _ratio,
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
      Canvas(recorder)..scale(_ratio),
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
      (_box.width * _ratio).round(),
      (_box.height * _ratio).round(),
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

void main() {
  test('the hand-drawn meadow differs a little from the plain one, in darker colour and never in black', () async {
    if (!ImageFilter.isShaderFilterSupported) {
      markTestSkipped('Impeller references');
      return;
    }
    final Uint8List plain = await _frameOf(handDrawn: false);
    final Uint8List drawn = await _frameOf(handDrawn: true);

    final Image reference = await _decoded(
      File('test/impeller/references/meadow_noon_desktop_1080.png')
          .readAsBytesSync(),
    );
    expect(reference.width, (_box.width * _ratio).round());
    expect(reference.height, (_box.height * _ratio).round());
    final Uint8List expected = await rgbaOf(reference);
    reference.dispose();
    final List<int> fromReference = sortedPixelDifferences(plain, expected);
    expect(percentileOf(fromReference, 0.5), lessThanOrEqualTo(1));
    expect(percentileOf(fromReference, 0.995), lessThanOrEqualTo(6));

    final List<int> between = sortedPixelDifferences(plain, drawn);
    expect(percentileOf(between, 0.5), lessThanOrEqualTo(2));

    int changed = 0;
    int darker = 0;
    int black = 0;
    for (int i = 0; i < plain.length; i += 4) {
      int widest = 0;
      for (int c = 0; c < 3; c++) {
        widest = math.max(widest, (plain[i + c] - drawn[i + c]).abs());
      }
      if (widest <= _changedAbove) {
        continue;
      }
      changed++;
      if (_luma(drawn, i) < _luma(plain, i)) {
        darker++;
      }
      if (drawn[i] < _blackBelow &&
          drawn[i + 1] < _blackBelow &&
          drawn[i + 2] < _blackBelow) {
        black++;
      }
    }
    final double share = changed / (plain.length / 4);
    final String seen =
        'changed $changed (${share.toStringAsFixed(4)}), darker $darker, '
        'black $black';
    expect(share, inInclusiveRange(0.004, 0.06), reason: seen);
    expect(darker / changed, greaterThanOrEqualTo(0.55), reason: seen);
    expect(black / changed, lessThanOrEqualTo(0.01), reason: seen);
  }, timeout: Timeout.none);
}
