import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/engine/meadow_sprites.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';
import '../support/meadow_pixels.dart';
import '../support/meadow_stage_harness.dart';

const int _leapYear = 2028;
const int _meadowKey = 20280229;
const double _latitude = 53.55;
const double _longitude = -113.4667;
const Size _wholeWorld = Size(1400, 640);
const int _stretchFirst = 200;
const int _stretchLast = 215;
const int _coverFloor = 24;
const List<double> _driftTimes = <double>[0, 6, 12, 18, 24, 30, 36, 42];

String _dateOf(int index) => captureDateKey(DateTime(_leapYear, 1, 1 + index));

int _indexOf(int month, int day) => DateTime.utc(
  _leapYear,
  month,
  day,
).difference(DateTime.utc(_leapYear)).inDays;

MeadowYear _fullYear() => MeadowYear.build(
  days: <Day>[
    for (int i = 0; i < 366; i++)
      dayOf(_dateOf(i), mood: moodOrder[(i ~/ 5) % moodOrder.length]),
  ],
  entryCounts: <String, int>{
    for (int i = 0; i < 366; i++) _dateOf(i): 1 + i % 4,
  },
  year: _leapYear,
  today: DateTime(_leapYear + 1, 3, 1),
);

MeadowYear _stretchYear(Mood stretch) => MeadowYear.build(
  days: <Day>[
    for (int i = 0; i < 366; i++)
      dayOf(
        _dateOf(i),
        mood: i >= _stretchFirst && i <= _stretchLast ? stretch : Mood.happy,
      ),
  ],
  entryCounts: <String, int>{
    for (int i = 0; i < 366; i++) _dateOf(i): 1 + i % 4,
  },
  year: _leapYear,
  today: DateTime(_leapYear + 1, 3, 1),
);

List<int> _visibleDays(MeadowPlants plants, int growthPoint) => <int>[
  for (final MeadowPlant plant in plants.plants)
    if (!plant.hidden && plant.dayIndex < growthPoint) plant.dayIndex,
]..sort();

typedef _Plants = ({MeadowYear year, MeadowPlants plants, MeadowPalette noon});

_Plants _plantsOfYear() {
  final MeadowYear year = _fullYear();
  final int seed = meadowSeed(_meadowKey, _leapYear);
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  return (
    year: year,
    plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
    noon: MeadowPalette.from(
      sky: skySceneAt(
        DateTime.utc(_leapYear, 6, 21, 19, 30),
        _latitude,
        _longitude,
      ),
      morning: false,
      heavyShare: year.heavyShare,
    ),
  );
}

MeadowFrame _frame(
  _Plants scene, {
  required double time,
  int? growthPoint,
  bool growAnimated = false,
  Map<int, double> reveals = const <int, double>{},
  MeadowRange? highlight,
  double highlightSince = double.negativeInfinity,
}) => MeadowFrame(
  palette: scene.noon,
  viewport: const MeadowViewport(scale: 1, offset: Offset.zero, pan: 0),
  time: time,
  animate: true,
  growthPoint: growthPoint ?? scene.year.limit,
  mode: MeadowSceneMode.page,
  growAnimated: growAnimated,
  reveals: reveals,
  highlight: highlight,
  highlightSince: highlightSince,
);

class _MistScene {
  _MistScene._({
    required this.year,
    required this.plants,
    required this.engine,
    required this.viewport,
  });

  factory _MistScene.build(MeadowYear year, MeadowPrograms programs) {
    final int seed = meadowSeed(_meadowKey, _leapYear);
    final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
    final MeadowPlants plants = buildMeadowPlants(
      seed: seed,
      year: year,
      terrain: terrain,
    );
    final MeadowViewport viewport = MeadowViewport.resolve(
      box: _wholeWorld,
      cover: false,
      focusX: terrain.sky.focusX,
    );
    return _MistScene._(
      year: year,
      plants: plants,
      engine: MeadowEngine(
        terrain: terrain,
        plants: plants,
        grass: buildMeadowGrass(seed: seed, terrain: terrain),
        density: viewport.scale,
        programs: programs,
      )..buildAll(),
      viewport: viewport,
    );
  }

  final MeadowYear year;
  final MeadowPlants plants;
  final MeadowEngine engine;
  final MeadowViewport viewport;

  Future<Uint8List> render({
    required MeadowPalette palette,
    required MeadowWindow? heaviest,
    required bool animate,
    required double time,
  }) async {
    final PictureRecorder recorder = PictureRecorder();
    engine.paint(
      Canvas(recorder),
      _wholeWorld,
      MeadowFrame(
        palette: palette,
        viewport: viewport,
        time: time,
        animate: animate,
        growthPoint: year.limit,
        mode: MeadowSceneMode.page,
        heaviest: heaviest,
      ),
    );
    final Picture picture = recorder.endRecording();
    final Image image = picture.toImageSync(
      _wholeWorld.width.toInt(),
      _wholeWorld.height.toInt(),
    );
    picture.dispose();
    final Uint8List pixels = await rgbaOf(image);
    image.dispose();
    return pixels;
  }

  void dispose() {
    engine.dispose();
  }
}

double? _coverAt(Uint8List misted, Uint8List clear, Color fog, int x, int y) {
  if (x < 0 ||
      y < 0 ||
      x >= _wholeWorld.width.toInt() ||
      y >= _wholeWorld.height.toInt()) {
    return null;
  }
  final int index = (y * _wholeWorld.width.toInt() + x) * 4;
  final List<double> fogChannels = <double>[
    fog.r * 255,
    fog.g * 255,
    fog.b * 255,
  ];
  int channel = 0;
  double reach = -1;
  for (int c = 0; c < 3; c++) {
    final double distance = (fogChannels[c] - clear[index + c]).abs();
    if (distance > reach) {
      reach = distance;
      channel = c;
    }
  }
  if (reach < _coverFloor) {
    return null;
  }
  return (misted[index + channel] - clear[index + channel]).abs() / reach;
}

void main() {
  final _Plants scene = _plantsOfYear();

  test('days past the growth point are hidden and new days grow in', () {
    final MeadowFrame held = _frame(scene, time: 12, growthPoint: 100);
    final List<int> shown = <int>[
      for (final MeadowPlant plant in scene.plants.plants)
        if (meadowPlantShown(held, plant) != null) plant.dayIndex,
    ]..sort();
    expect(shown.where((int day) => day >= 100), isEmpty);
    expect(shown, _visibleDays(scene.plants, 100));

    final MeadowPlant hundredth = scene.plants.plants.firstWhere(
      (MeadowPlant plant) => plant.dayIndex == 100,
    );
    expect(hundredth.hidden, isFalse);
    const double revealed = 20;
    double scaleAt(double time) {
      final MeadowFrame frame = _frame(
        scene,
        time: time,
        growthPoint: 101,
        growAnimated: true,
        reveals: const <int, double>{100: revealed},
      );
      expect(
        scene.plants.plants.where(
          (MeadowPlant plant) =>
              plant.dayIndex > 100 && meadowPlantShown(frame, plant) != null,
        ),
        isEmpty,
      );
      return meadowPlantShown(frame, hundredth)!.scale;
    }

    expect(scaleAt(revealed), closeTo(0.04, 0.002));
    expect(scaleAt(revealed + 0.5), inExclusiveRange(0.04, 1.1));
    expect(scaleAt(revealed + 1), closeTo(1, 1e-4));
  });

  test('a highlighted range dims every other flower to a fifth', () {
    final MeadowRange june = MeadowRange(
      first: _indexOf(6, 1),
      last: _indexOf(6, 30),
      key: 'june',
    );
    const double since = 30;
    Map<int, double> flowersAt(double time) {
      final MeadowFrame frame = _frame(
        scene,
        time: time,
        highlight: june,
        highlightSince: since,
      );
      return <int, double>{
        for (final MeadowPlant plant in scene.plants.plants)
          if (meadowPlantShown(frame, plant)
              case final ({double scale, double opacity}) shown)
            plant.dayIndex: shown.opacity,
      };
    }

    final Map<int, double> easing = flowersAt(since + 0.1);
    final Map<int, double> settled = flowersAt(since + 0.35);

    expect(
      settled.keys.toList()..sort(),
      _visibleDays(scene.plants, scene.year.limit),
    );
    for (final MapEntry<int, double> flower in settled.entries) {
      final bool inJune = flower.key >= june.first && flower.key <= june.last;
      expect(
        flower.value,
        closeTo(inJune ? 1 : meadowEngineDimmedOpacity, 0.003),
        reason: 'day ${flower.key}',
      );
      if (!inJune) {
        expect(
          easing[flower.key]!,
          inExclusiveRange(meadowEngineDimmedOpacity, 1),
        );
      }
    }
    expect(
      settled.keys.where((int day) => day >= june.first && day <= june.last),
      isNotEmpty,
    );
  });

  test(
    'blooms stay readable under the mist and the mist stays visible',
    () async {
      final _MistScene mist = _MistScene.build(
        _stretchYear(Mood.sad),
        await MeadowPrograms.load(),
      );
      addTearDown(mist.dispose);
      final MeadowWindow heaviest = mist.year.heaviest!;
      expect(heaviest.first, _stretchFirst);
      expect(heaviest.last, _stretchLast);
      expect(heaviest.mean, lessThanOrEqualTo(-0.6));
      final SkyScene dawn = skySceneAt(
        DateTime.utc(2025, 6, 30, 11, 25),
        _latitude,
        _longitude,
      );
      expect(dawn.sunAltitude, inInclusiveRange(0, 2));
      final List<(int, int)> heads = <(int, int)>[
        for (final MeadowPlant plant in mist.plants.plants)
          if (!plant.hidden &&
              plant.dayIndex >= _stretchFirst &&
              plant.dayIndex <= _stretchLast)
            for (final Offset head in plant.heads)
              (
                mist.viewport.toLocal(head).dx.floor(),
                mist.viewport.toLocal(head).dy.floor(),
              ),
      ];
      expect(heads, isNotEmpty);
      expect(mist.plants.pockets, hasLength(5));
      final List<Rect> patches = <Rect>[
        for (final MeadowMistPocket pocket in mist.plants.pockets)
          Rect.fromPoints(
            mist.viewport.toLocal(pocket.bounds.topLeft),
            mist.viewport.toLocal(pocket.bounds.bottomRight),
          ),
      ];
      final Rect around = patches.reduce(
        (Rect a, Rect b) => a.expandToInclude(b),
      );

      void expectReadableHeads(
        Uint8List misted,
        Uint8List clear,
        Color fog,
        String reason,
      ) {
        int measured = 0;
        for (final (int x, int y) in heads) {
          final double? cover = _coverAt(misted, clear, fog, x, y);
          if (cover == null) {
            continue;
          }
          measured++;
          expect(
            cover,
            lessThanOrEqualTo(0.5),
            reason: '$reason head ($x, $y)',
          );
        }
        expect(measured, greaterThan(0), reason: reason);
      }

      for (final (String name, SkyScene sky, bool morning)
          in <(String, SkyScene, bool)>[
            ('noon', meadowNoon, false),
            ('dawn', dawn, true),
            ('midnight', meadowMidnight, false),
          ]) {
        final MeadowPalette palette = meadowPaletteWithLight(
          MeadowPalette.from(
            sky: sky,
            morning: morning,
            heavyShare: mist.year.heavyShare,
          ),
          raysOpacity: 0,
          overlayAlpha: 0,
          overlayCentreAlpha: 0,
        );
        final Uint8List stillMisted = await mist.render(
          palette: palette,
          heaviest: heaviest,
          animate: false,
          time: 0,
        );
        final Uint8List stillClear = await mist.render(
          palette: palette,
          heaviest: null,
          animate: false,
          time: 0,
        );
        expectReadableHeads(
          stillMisted,
          stillClear,
          palette.fog,
          '$name still',
        );
        double densest = 0;
        for (int y = around.top.floor(); y < around.bottom.ceil(); y++) {
          for (int x = around.left.floor(); x < around.right.ceil(); x++) {
            final Offset centre = Offset(x + 0.5, y + 0.5);
            if (!patches.any((Rect patch) => patch.contains(centre))) {
              continue;
            }
            final double? cover = _coverAt(
              stillMisted,
              stillClear,
              palette.fog,
              x,
              y,
            );
            if (cover != null && cover > densest) {
              densest = cover;
            }
          }
        }
        expect(densest, greaterThanOrEqualTo(0.5 * palette.fogP), reason: name);
        expect(densest, lessThanOrEqualTo(palette.fogP + 0.05), reason: name);
        for (final double time in _driftTimes) {
          final Uint8List misted = await mist.render(
            palette: palette,
            heaviest: heaviest,
            animate: true,
            time: time,
          );
          final Uint8List clear = await mist.render(
            palette: palette,
            heaviest: null,
            animate: true,
            time: time,
          );
          expectReadableHeads(misted, clear, palette.fog, '$name at $time s');
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
