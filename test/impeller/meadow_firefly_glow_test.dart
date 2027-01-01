import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_atlas.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_plant.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/engine/meadow_sprites.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_creature_art.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';

// RECEIPTS_ACK='the first run failed to compile on a missing import'

const double _zoom = 4;
const int _side = 240;
const int _mostDifference = 2;
const int _leastGlow = 100;
const Color _night = Color(0xFF141C28);
const MeadowFireflyPose _firefly = MeadowFireflyPose(
  position: meadowLightVignetteCentre,
  size: 4.2,
  opacity: 1,
  inMist: false,
);

Future<Uint8List> _overNight(void Function(Canvas canvas) paint) async {
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder)
    ..drawColor(_night, BlendMode.src)
    ..translate(_side / 2, _side / 2)
    ..scale(_zoom)
    ..translate(-_firefly.position.dx, -_firefly.position.dy);
  paint(canvas);
  final Picture picture = recorder.endRecording();
  final Image image = picture.toImageSync(_side, _side);
  picture.dispose();
  try {
    return await rgbaOf(image);
  } finally {
    image.dispose();
  }
}

int _widestGap(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  int widest = 0;
  for (int i = 0; i < a.length; i++) {
    widest = math.max(widest, (a[i] - b[i]).abs());
  }
  return widest;
}

void main() {
  for (final double density in const <double>[0.5, 1, 2]) {
    test('a firefly keeps its whole round glow at density $density', () async {
      final MeadowYear year = meadowPixelsLeapYear();
      final int seed = meadowSeed(20280229, meadowPixelsYear);
      final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
      final MeadowPlants plants = buildMeadowPlants(
        seed: seed,
        year: year,
        terrain: terrain,
      );
      final MeadowMasks masks = MeadowMasks(
        terrain: terrain,
        grass: buildMeadowGrass(seed: seed, terrain: terrain),
        density: density,
      );
      addTearDown(masks.dispose);
      while (!masks.isBuilt) {
        masks.step();
      }
      final MeadowPlantAtlas atlas = MeadowPlantAtlas(plants, density: density);
      addTearDown(atlas.dispose);
      final MeadowCreatureArt creatures = MeadowCreatureArt.build(
        density: density,
      );
      addTearDown(creatures.dispose);
      final MeadowPrograms programs = await MeadowPrograms.load();
      final MeadowSprites sprites = MeadowSprites(
        terrain: terrain,
        plants: plants,
        masks: masks,
        atlas: atlas,
        rims: MeadowPlantRims(plants, atlas),
        creatures: creatures,
        order: MeadowItemOrder(masks, plants),
        falls: programs.falls,
        light: programs.light,
      );
      addTearDown(sprites.dispose);
      final MeadowPalette midnight = meadowPixelsPalettes(year)['midnight']!;
      final MeadowLight light = MeadowLight(
        palette: midnight,
        now: 0,
        landTop: masks.mountainRect.top,
        land: (Offset _) => 1,
      );
      expect(light.vignette(_firefly.position).isClear, isTrue);
      final MeadowFrame frame = MeadowFrame(
        palette: midnight,
        viewport: const MeadowViewport(scale: 1, offset: Offset.zero, pan: 0),
        time: 0,
        animate: false,
        growthPoint: year.limit,
        mode: MeadowSceneMode.full,
        fireflies: const <MeadowFireflyPose>[_firefly],
      );

      final Uint8List empty = await _overNight((Canvas canvas) {});
      final Uint8List whole = await _overNight(
        (Canvas canvas) => creatures.paintFireflies(
          canvas,
          const <MeadowFireflyPose>[_firefly],
        ),
      );
      final Uint8List drawn = await _overNight(
        (Canvas canvas) => sprites.paintFireflies(canvas, frame, light),
      );

      expect(_widestGap(whole, empty), greaterThan(_leastGlow));
      expect(_widestGap(drawn, whole), lessThanOrEqualTo(_mostDifference));
    });
  }
}
