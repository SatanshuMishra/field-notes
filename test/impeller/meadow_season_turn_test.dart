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

class _Scene {
  _Scene(this.engine, this.terrain, this.year);

  final MeadowEngine engine;
  final MeadowTerrain terrain;
  final MeadowYear year;

  int get width => (_box.width * _ratio).round();

  int get height => (_box.height * _ratio).round();

  Future<Uint8List> at(SeasonMoment season) =>
      _painted(engine, terrain, year, _noon, season: season);

  Future<double> paleAt(SeasonMoment season) async =>
      _Looks.of(await at(season), width, height).pale;
}

Future<_Scene> _scene() async {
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
  return _Scene(engine, terrain, year);
}

double _meanDifference(Uint8List a, Uint8List b) {
  int sum = 0;
  for (int i = 0; i < a.length; i++) {
    if (i % 4 != 3) {
      sum += (a[i] - b[i]).abs();
    }
  }
  return sum / (a.length / 4 * 3);
}

void main() {
  test(
    'a half turn is a mix of turned and unturned things and never an even fade',
    () async {
      final _Scene scene = await _scene();
      for (final (Season old, Season next) in <(Season, Season)>[
        (Season.summer, Season.autumn),
        (Season.winter, Season.spring),
      ]) {
        final Uint8List a = await scene.at(SeasonMoment.settled(old));
        final Uint8List b = await scene.at(SeasonMoment.settled(next));
        final Uint8List m = await scene.at(
          SeasonMoment(season: old, next: next, turn: 0.5),
        );
        int counted = 0;
        int unturned = 0;
        int turned = 0;
        final int from = (scene.height * 0.4).ceil();
        for (int y = from; y < scene.height; y++) {
          for (int x = 0; x < scene.width; x++) {
            final int i = (y * scene.width + x) * 4;
            int widest = 0;
            double along = 0;
            double length = 0;
            for (int c = 0; c < 3; c++) {
              final int change = b[i + c] - a[i + c];
              widest = math.max(widest, change.abs());
              along += (m[i + c] - a[i + c]) * change;
              length += change * change;
            }
            if (widest < 40) {
              continue;
            }
            counted++;
            final double u = (along / length).clamp(0.0, 1.0);
            if (u <= 0.15) {
              unturned++;
            }
            if (u >= 0.85) {
              turned++;
            }
          }
        }
        final String reason =
            '$old to $next: $unturned unturned, $turned turned of $counted';
        expect(counted, greaterThan(0), reason: reason);
        expect(unturned / counted, greaterThanOrEqualTo(0.15), reason: reason);
        expect(turned / counted, greaterThanOrEqualTo(0.15), reason: reason);
      }
    },
    timeout: Timeout.none,
  );

  test('each day of a turn changes the picture by a small step', () async {
    final _Scene scene = await _scene();
    for (final (Season old, Season next, double most)
        in <(Season, Season, double)>[
          (Season.summer, Season.autumn, 0.12),
          (Season.autumn, Season.winter, 0.3),
        ]) {
      final List<Uint8List> days = <Uint8List>[
        for (int k = 0; k <= 21; k++)
          await scene.at(SeasonMoment(season: old, next: next, turn: k / 21)),
      ];
      final double whole = _meanDifference(days.first, days.last);
      final List<double> steps = <double>[
        for (int k = 0; k < 21; k++) _meanDifference(days[k], days[k + 1]),
      ];
      final String reason =
          '$old to $next: whole ${whole.toStringAsFixed(3)}, days '
          '${steps.map((double d) => (d / whole).toStringAsFixed(3)).join(' ')}';
      expect(whole, greaterThan(0), reason: reason);
      for (final double step in steps) {
        expect(step, lessThanOrEqualTo(most * whole), reason: reason);
      }
      if (next == Season.autumn) {
        expect(
          steps.where((double step) => step > 0).length,
          greaterThanOrEqualTo(17),
          reason: reason,
        );
      }
    }
  }, timeout: Timeout.none);

  test(
    'snow whitens the ground in the middle week of the turn into winter',
    () async {
      final _Scene scene = await _scene();
      final double a = await scene.paleAt(
        const SeasonMoment.settled(Season.autumn),
      );
      final double w = await scene.paleAt(
        const SeasonMoment.settled(Season.winter),
      );
      Future<double> paleAt(double turn) => scene.paleAt(
        SeasonMoment(season: Season.autumn, next: Season.winter, turn: turn),
      );
      final double third = await paleAt(1 / 3);
      final double half = await paleAt(0.5);
      final double twoThirds = await paleAt(2 / 3);
      final String reason =
          'autumn $a, winter $w, a third $third, half $half, two thirds '
          '$twoThirds';
      expect(third, lessThanOrEqualTo(a + 0.1 * (w - a)), reason: reason);
      expect(half, greaterThanOrEqualTo(a + 0.25 * (w - a)), reason: reason);
      expect(half, lessThanOrEqualTo(a + 0.75 * (w - a)), reason: reason);
      expect(
        twoThirds,
        greaterThanOrEqualTo(a + 0.9 * (w - a)),
        reason: reason,
      );
    },
    timeout: Timeout.none,
  );
}
