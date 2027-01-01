import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';
import '../features/garden/support/meadow_stage_harness.dart';

const double _scale = 1;
const double _edge = 3;
const int _unchanged = 1;
const int _toward = 3;
const List<int> _vignette = <int>[40, 30, 20];
const double _spriteTintSpill = 0.0001;
const int _shadedBy = 3;
const Size _box = Size(meadowWorldWidth * _scale, meadowWorldHeight * _scale);
const MeadowViewport _wholeLand = MeadowViewport(
  scale: _scale,
  offset: Offset.zero,
  pan: 0,
);

Future<Uint8List> _render(MeadowEngine engine, MeadowFrame frame) async {
  final PictureRecorder recorder = PictureRecorder();
  engine.paint(Canvas(recorder), _box, frame);
  final Picture picture = recorder.endRecording();
  final Image image = picture.toImageSync(
    _box.width.round(),
    _box.height.round(),
  );
  picture.dispose();
  try {
    return await rgbaOf(image);
  } finally {
    image.dispose();
  }
}

MeadowFrame _frameOf(MeadowPalette palette, MeadowYear year) => MeadowFrame(
  palette: palette,
  viewport: _wholeLand,
  time: 0,
  animate: false,
  growthPoint: year.limit,
  mode: MeadowSceneMode.full,
);

void main() {
  test(
    'the night overlay darkens exactly the land and never lights it',
    () async {
      final MeadowYear year = meadowPixelsLeapYear();
      final int seed = meadowSeed(20280229, meadowPixelsYear);
      final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
      final MeadowEngine engine = MeadowEngine(
        terrain: terrain,
        plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
        grass: buildMeadowGrass(seed: seed, terrain: terrain),
        density: _scale,
        programs: await MeadowPrograms.load(),
      )..buildAll();
      addTearDown(engine.dispose);
      final MeadowPalette midnight = meadowPixelsPalettes(year)['midnight']!;
      expect(midnight.overlayAlpha, greaterThan(0));
      final MeadowPalette unshaded = meadowPaletteWithLight(
        midnight,
        overlayAlpha: 0,
        overlayCentreAlpha: 0,
      );

      final Uint8List shaded = await _render(engine, _frameOf(midnight, year));
      final Uint8List open = await _render(engine, _frameOf(unshaded, year));
      expect(shaded.length, open.length);

      final Path land = Path();
      for (final List<Offset> outline in terrain.sky.nightClip) {
        land.addPolygon(outline, true);
      }
      final Rect landBounds = land.getBounds();
      bool inLand(Offset at) => at.dy >= landBounds.bottom || land.contains(at);

      final Color overlay = midnight.overlayColour;
      final List<int> shade = <int>[
        (overlay.r * 255).round(),
        (overlay.g * 255).round(),
        (overlay.b * 255).round(),
      ];
      final int width = _box.width.round();
      int landPixels = 0;
      int darkened = 0;
      final List<String> lit = <String>[];
      final List<String> leaked = <String>[];
      for (int i = 0; i < shaded.length; i += 4) {
        final int pixel = i ~/ 4;
        final Offset centre = Offset(
          (pixel % width + 0.5) / _scale,
          (pixel ~/ width + 0.5) / _scale,
        );
        final List<bool> around = <bool>[
          for (final Offset shift in const <Offset>[
            Offset(-_edge, -_edge),
            Offset(_edge, -_edge),
            Offset(-_edge, _edge),
            Offset(_edge, _edge),
          ])
            inLand(centre + shift),
        ];
        if (around.any((bool inside) => inside != around.first)) {
          continue;
        }
        int darker = 0;
        int moved = 0;
        bool beyond = false;
        for (int channel = 0; channel < 3; channel++) {
          final int before = open[i + channel];
          final int after = shaded[i + channel];
          final int delta = after - before;
          darker = -delta > darker ? -delta : darker;
          moved = delta.abs() > moved ? delta.abs() : moved;
          final List<int> ends = <int>[
            before,
            shade[channel],
            _vignette[channel],
          ];
          final int low = ends.reduce(math.min);
          final int high = ends.reduce(math.max);
          beyond = beyond || after < low - _toward || after > high + _toward;
        }
        if (around.first) {
          landPixels++;
          if (darker >= _shadedBy) {
            darkened++;
          }
          if (beyond) {
            lit.add('$centre');
          }
        } else if (moved > _unchanged) {
          leaked.add('$centre');
        }
      }
      printOnFailure('land $landPixels darkened $darkened');
      expect(landPixels, greaterThan(shaded.length ~/ 4 ~/ 4));
      expect(darkened, greaterThan(landPixels ~/ 2));
      expect(lit, isEmpty);
      expect(
        leaked.length,
        lessThanOrEqualTo(shaded.length ~/ 4 * _spriteTintSpill),
        reason: '$leaked',
      );
    },
  );
}
