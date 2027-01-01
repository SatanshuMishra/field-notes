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

const Size _box = Size(960, 540);
const double _ratio = 1;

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

class _Looks {
  const _Looks({
    required this.green,
    required this.gold,
    required this.pale,
    required this.luma,
    required this.saturation,
  });

  factory _Looks.of(Uint8List rgba, int width, int height) {
    int green = 0;
    int gold = 0;
    int pale = 0;
    int lower = 0;
    double luma = 0;
    double saturation = 0;
    final int pixels = width * height;
    for (int i = 0; i < pixels; i++) {
      final int r = rgba[i * 4];
      final int g = rgba[i * 4 + 1];
      final int b = rgba[i * 4 + 2];
      final int most = math.max(r, math.max(g, b));
      final int least = math.min(r, math.min(g, b));
      final double s = most == 0 ? 0 : (most - least) / most;
      final double hue = _hueOf(r, g, b, most, least);
      if (hue >= 70 && hue <= 160 && s >= 0.25) {
        green++;
      }
      if (hue >= 25 && hue <= 50 && s >= 0.45 && most / 255 >= 0.5) {
        gold++;
      }
      if (i ~/ width >= height * 0.55) {
        lower++;
        if (least >= 150 && most - least <= 45) {
          pale++;
        }
      }
      luma += 0.299 * r + 0.587 * g + 0.114 * b;
      saturation += s;
    }
    return _Looks(
      green: green / pixels,
      gold: gold / pixels,
      pale: pale / lower,
      luma: luma / pixels,
      saturation: saturation / pixels,
    );
  }

  final double green;
  final double gold;
  final double pale;
  final double luma;
  final double saturation;

  @override
  String toString() =>
      'green ${green.toStringAsFixed(4)}, gold ${gold.toStringAsFixed(4)}, '
      'pale ${pale.toStringAsFixed(4)}, luma ${luma.toStringAsFixed(2)}, '
      'saturation ${saturation.toStringAsFixed(4)}';
}

double _hueOf(int r, int g, int b, int most, int least) {
  if (most == least) {
    return 0;
  }
  final double range = (most - least).toDouble();
  final double hue = most == r
      ? 60 * (((g - b) / range) % 6)
      : most == g
      ? 60 * ((b - r) / range + 2)
      : 60 * ((r - g) / range + 4);
  return hue < 0 ? hue + 360 : hue;
}

Future<Uint8List> _painted(
  MeadowEngine engine,
  MeadowTerrain terrain,
  MeadowYear year,
  SkyScene sky, {
  SeasonMoment? season,
}) async {
  final MeadowPalette palette = MeadowPalette.from(
    sky: sky,
    morning: false,
    heavyShare: year.heavyShare,
  );
  final MeadowViewport viewport = MeadowViewport.resolve(
    box: _box,
    cover: true,
    focusX: terrain.sky.focusX,
  );
  final MeadowFrame frame = season == null
      ? MeadowFrame(
          palette: palette,
          viewport: viewport,
          time: 0,
          animate: false,
          growthPoint: year.limit,
          mode: MeadowSceneMode.full,
        )
      : MeadowFrame(
          palette: palette,
          viewport: viewport,
          time: 0,
          animate: false,
          growthPoint: year.limit,
          mode: MeadowSceneMode.full,
          season: season,
        );
  final PictureRecorder recorder = PictureRecorder();
  engine.paint(Canvas(recorder)..scale(_ratio), _box, frame);
  final Picture picture = recorder.endRecording();
  final Image image = await picture.toImage(
    (_box.width * _ratio).round(),
    (_box.height * _ratio).round(),
  );
  picture.dispose();
  final ByteData data = (await image.toByteData())!;
  image.dispose();
  return data.buffer.asUint8List();
}

void main() {
  test(
    'the four settled seasons read as spring, summer, autumn and winter',
    () async {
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
      );
      addTearDown(engine.dispose);
      engine.buildAll();
      final int width = (_box.width * _ratio).round();
      final int height = (_box.height * _ratio).round();
      Future<_Looks> look(SkyScene sky, Season season) async => _Looks.of(
        await _painted(
          engine,
          terrain,
          year,
          sky,
          season: SeasonMoment.settled(season),
        ),
        width,
        height,
      );

      final Uint8List plain = await _painted(engine, terrain, year, _noon);
      final Uint8List summerBytes = await _painted(
        engine,
        terrain,
        year,
        _noon,
        season: const SeasonMoment.settled(Season.summer),
      );
      expect(listEquals(summerBytes, plain), isTrue);

      final _Looks summer = _Looks.of(plain, width, height);
      final _Looks spring = await look(_noon, Season.spring);
      final _Looks autumn = await look(_noon, Season.autumn);
      final _Looks winter = await look(_noon, Season.winter);
      final String seen =
          'summer $summer\nspring $spring\nautumn $autumn\nwinter $winter';
      expect(
        spring.green,
        greaterThanOrEqualTo(1.05 * summer.green),
        reason: seen,
      );
      expect(spring.luma, greaterThanOrEqualTo(summer.luma + 2), reason: seen);
      expect(autumn.green, lessThanOrEqualTo(0.7 * summer.green), reason: seen);
      expect(
        autumn.gold,
        greaterThanOrEqualTo(summer.gold + 0.008),
        reason: seen,
      );
      expect(winter.pale, greaterThanOrEqualTo(0.35), reason: seen);
      expect(summer.pale, lessThanOrEqualTo(0.05), reason: seen);
      expect(
        winter.saturation,
        lessThanOrEqualTo(0.7 * summer.saturation),
        reason: seen,
      );

      final _Looks summerNight = await look(_midnight, Season.summer);
      final _Looks winterNight = await look(_midnight, Season.winter);
      expect(
        winterNight.luma,
        greaterThanOrEqualTo(summerNight.luma + 6),
        reason: 'summer $summerNight\nwinter $winterNight',
      );
    },
    timeout: Timeout.none,
  );
}
