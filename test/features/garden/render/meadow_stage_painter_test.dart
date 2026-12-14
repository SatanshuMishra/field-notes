import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_creature_art.dart';
import 'package:field_notes/features/garden/render/meadow_layers.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/render/meadow_rays.dart';
import 'package:field_notes/features/garden/render/meadow_stage_painter.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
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
const Size _phoneScreen = Size(411.4, 868.6);
const double _phoneRatio = 2.625;
const int _drawBudget = 400;
const int _atlasBudget = 80;
const double _step = 1 / 60;
const double _settle = 40;
const Size _wholeWorld = Size(1400, 640);
const int _stretchFirst = 200;
const int _stretchLast = 215;
const int _coverFloor = 24;
const List<double> _driftTimes = <double>[0, 6, 12, 18, 24, 30, 36, 42];
const Set<String> _atlasCalls = <String>{'drawAtlas', 'drawRawAtlas'};
const Set<String> _imageAndGradientDraws = <String>{
  'drawRect',
  'drawOval',
  'drawCircle',
  'drawImage',
  'drawImageRect',
  'drawAtlas',
  'drawRawAtlas',
  'drawVertices',
  'drawParagraph',
  'drawPaint',
};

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

MeadowPalette _paletteAt(DateTime instant, MeadowYear year) =>
    MeadowPalette.from(
      sky: skySceneAt(instant, _latitude, _longitude),
      morning: false,
      heavyShare: year.heavyShare,
    );

class _Call {
  const _Call(this.name, this.arguments);

  final String name;
  final List<Object?> arguments;
}

class _RecordingCanvas implements Canvas {
  final List<_Call> calls = <_Call>[];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    final String symbol = invocation.memberName.toString();
    calls.add(
      _Call(
        symbol.substring(symbol.indexOf('"') + 1, symbol.lastIndexOf('"')),
        invocation.positionalArguments,
      ),
    );
    return null;
  }

  Iterable<_Call> named(Set<String> names) =>
      calls.where((_Call call) => names.contains(call.name));

  int count(String name) => named(<String>{name}).length;

  List<_Call> get draws => <_Call>[
    for (final _Call call in calls)
      if (call.name.startsWith('draw')) call,
  ];

  List<(int, int)> get layers {
    final List<(int, bool)> open = <(int, bool)>[];
    final List<(int, int)> spans = <(int, int)>[];
    for (int i = 0; i < calls.length; i++) {
      switch (calls[i].name) {
        case 'save':
          open.add((i, false));
        case 'saveLayer':
          open.add((i, true));
        case 'restore':
          final (int start, bool layer) = open.removeLast();
          if (layer) {
            spans.add((start, i));
          }
      }
    }
    return spans;
  }
}

bool _masksWithDstIn(_Call call) =>
    call.name == 'drawImageRect' &&
    (call.arguments[3]! as Paint).blendMode == BlendMode.dstIn;

Rect _drawnOvalBounds(_Call call) {
  final Rect oval = call.arguments[0]! as Rect;
  final Paint paint = call.arguments[1]! as Paint;
  return paint.style == PaintingStyle.stroke
      ? oval.inflate(paint.strokeWidth / 2)
      : oval;
}

class _Sprite {
  const _Sprite({
    required this.image,
    required this.source,
    required this.scale,
    required this.alpha,
  });

  final Image image;
  final Rect source;
  final double scale;
  final double alpha;
}

List<_Sprite> _spritesOf(_Call call) {
  final Image image = call.arguments[0]! as Image;
  if (call.name == 'drawRawAtlas') {
    final Float32List transforms = call.arguments[1]! as Float32List;
    final Float32List rects = call.arguments[2]! as Float32List;
    final Int32List? colours = call.arguments[3] as Int32List?;
    return <_Sprite>[
      for (int i = 0; i < rects.length ~/ 4; i++)
        _Sprite(
          image: image,
          source: Rect.fromLTRB(
            rects[i * 4],
            rects[i * 4 + 1],
            rects[i * 4 + 2],
            rects[i * 4 + 3],
          ),
          scale: math.sqrt(
            transforms[i * 4] * transforms[i * 4] +
                transforms[i * 4 + 1] * transforms[i * 4 + 1],
          ),
          alpha: colours == null ? 1 : (colours[i] >> 24 & 0xFF) / 255,
        ),
    ];
  }
  final List<RSTransform> transforms = call.arguments[1]! as List<RSTransform>;
  final List<Rect> rects = call.arguments[2]! as List<Rect>;
  final List<Color>? colours = call.arguments[3] as List<Color>?;
  return <_Sprite>[
    for (int i = 0; i < rects.length; i++)
      _Sprite(
        image: image,
        source: rects[i],
        scale: math.sqrt(
          transforms[i].scos * transforms[i].scos +
              transforms[i].ssin * transforms[i].ssin,
        ),
        alpha: colours == null ? 1 : colours[i].a,
      ),
  ];
}

class _Scene {
  _Scene._({
    required this.year,
    required this.terrain,
    required this.plants,
    required this.layers,
    required this.atlas,
    required this.creatures,
    required this.rays,
    required this.viewport,
    required this.noon,
    required this.midnight,
    required this.dayPoses,
    required this.nightPoses,
  });

  factory _Scene.build() {
    final MeadowYear year = _fullYear();
    final int seed = meadowSeed(_meadowKey, _leapYear);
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
    final MeadowViewport viewport = MeadowViewport.resolve(
      box: _phoneScreen,
      cover: true,
      focusX: terrain.sky.focusX,
    );
    final double density = viewport.scale * _phoneRatio;
    final MeadowPalette noon = _paletteAt(
      DateTime.utc(_leapYear, 6, 21, 19, 30),
      year,
    );
    final MeadowPalette midnight = _paletteAt(
      DateTime.utc(_leapYear, 1, 15, 7),
      year,
    );
    final MeadowLayers layers =
        MeadowLayers(
            terrain: terrain,
            grass: grass,
            density: MeadowLayers.fitDensity(
              terrain: terrain,
              grass: grass,
              density: density,
              maxBytes: meadowLayerBudget,
            ),
          )
          ..recolour(noon)
          ..buildAll();
    final MeadowPlantAtlas atlas = MeadowPlantAtlas(plants, density: density)
      ..buildAll();
    List<MeadowPlant> targets() => <MeadowPlant>[
      for (final MeadowPlant plant in plants.plants)
        if (!plant.hidden && plant.mood != null) plant,
    ];
    _Poses settle(MeadowPalette palette) {
      final MeadowAmbience ambience = MeadowAmbience(
        seed: seed,
        terrain: terrain,
        plants: plants,
        year: year,
      );
      for (double t = 0; t < _settle; t += _step) {
        ambience.step(
          _step,
          targets: targets(),
          dayLife: palette.dayLife,
          fireflies: palette.fireflies,
        );
      }
      return _Poses(
        bees: ambience.bees,
        butterflies: ambience.butterflies,
        fireflies: ambience.fireflies,
      );
    }

    return _Scene._(
      year: year,
      terrain: terrain,
      plants: plants,
      layers: layers,
      atlas: atlas,
      creatures: MeadowCreatureArt.build(density: density),
      rays: MeadowRays(noon)..buildAll(),
      viewport: viewport,
      noon: noon,
      midnight: midnight,
      dayPoses: settle(noon),
      nightPoses: settle(midnight),
    );
  }

  final MeadowYear year;
  final MeadowTerrain terrain;
  final MeadowPlants plants;
  final MeadowLayers layers;
  final MeadowPlantAtlas atlas;
  final MeadowCreatureArt creatures;
  final MeadowRays rays;
  final MeadowViewport viewport;
  final MeadowPalette noon;
  final MeadowPalette midnight;
  final _Poses dayPoses;
  final _Poses nightPoses;

  late final Map<(Image, double, double), int> _dayOfSprite =
      <(Image, double, double), int>{
        for (final MeadowPlantSprite sprite in atlas.sprites)
          (atlas.imageOf(sprite.sheet)!, sprite.source.left, sprite.source.top):
              sprite.dayIndex,
      };

  List<int> visibleDays(int growthPoint) => <int>[
    for (final MeadowPlant plant in plants.plants)
      if (!plant.hidden && plant.dayIndex < growthPoint) plant.dayIndex,
  ]..sort();

  _RecordingCanvas paint({
    required double time,
    MeadowPalette? palette,
    _Poses? poses,
    int? growthPoint,
    bool growAnimated = false,
    Map<int, double> reveals = const <int, double>{},
    MeadowRange? highlight,
    double highlightSince = double.negativeInfinity,
    Offset? spot,
  }) {
    final MeadowPalette light = palette ?? noon;
    final _Poses creaturePoses = poses ?? dayPoses;
    final int point = growthPoint ?? year.limit;
    layers
      ..recolour(light)
      ..buildAll();
    rays.recolour(light);
    final _RecordingCanvas canvas = _RecordingCanvas();
    MeadowStagePainter(
      layers: layers,
      layersRevision: layers.revision,
      atlas: atlas,
      creatures: creatures,
      rays: rays,
      raysRevision: rays.revision,
      terrain: terrain,
      plants: plants,
      heaviest: year.heaviest,
      palette: light,
      viewport: viewport,
      time: time,
      animate: true,
      growthPoint: point,
      growAnimated: growAnimated,
      reveals: reveals,
      highlight: highlight,
      highlightSince: highlightSince,
      spot: spot,
      bees: creaturePoses.bees,
      butterflies: creaturePoses.butterflies,
      fireflies: creaturePoses.fireflies,
      mode: MeadowSceneMode.page,
      caption: meadowStageCaption(
        year: _leapYear,
        growthPoint: point,
        daysInYear: year.daysInYear,
        mode: MeadowSceneMode.page,
      ),
    ).paint(canvas, _phoneScreen);
    return canvas;
  }

  Map<int, _Sprite> flowers(_RecordingCanvas canvas) {
    final Map<int, _Sprite> byDay = <int, _Sprite>{};
    for (final _Call call in canvas.named(_atlasCalls)) {
      for (final _Sprite sprite in _spritesOf(call)) {
        final int? day =
            _dayOfSprite[(sprite.image, sprite.source.left, sprite.source.top)];
        if (day != null) {
          expect(byDay.containsKey(day), isFalse, reason: 'day $day twice');
          byDay[day] = sprite;
        }
      }
    }
    return byDay;
  }

  void dispose() {
    layers.dispose();
    atlas.dispose();
    creatures.dispose();
    rays.dispose();
  }
}

class _Poses {
  const _Poses({
    required this.bees,
    required this.butterflies,
    required this.fireflies,
  });

  final List<MeadowFlyerPose> bees;
  final List<MeadowFlyerPose> butterflies;
  final List<MeadowFireflyPose> fireflies;
}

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

MeadowPalette _withoutTint(MeadowPalette palette) => MeadowPalette(
  skyTop: palette.skyTop,
  skyMiddle: palette.skyMiddle,
  skyHorizon: palette.skyHorizon,
  warmGlowColour: palette.warmGlowColour,
  warmGlowCentre: palette.warmGlowCentre,
  sunColour: palette.sunColour,
  sunPosition: palette.sunPosition,
  moonPosition: palette.moonPosition,
  moonOpacity: palette.moonOpacity,
  moonGlowColour: palette.moonGlowColour,
  moonShadeOffset: palette.moonShadeOffset,
  moonShadeColour: palette.moonShadeColour,
  starsOpacity: palette.starsOpacity,
  milkyOpacity: palette.milkyOpacity,
  raysOpacity: 0,
  raysGlowAlpha: palette.raysGlowAlpha,
  m0: palette.m0,
  m0b: palette.m0b,
  m1t: palette.m1t,
  m1b: palette.m1b,
  m1d: palette.m1d,
  r1: palette.r1,
  r2: palette.r2,
  rS: palette.rS,
  rL: palette.rL,
  scr: palette.scr,
  fo1: palette.fo1,
  fo2: palette.fo2,
  fo3: palette.fo3,
  wf: palette.wf,
  wfHi: palette.wfHi,
  snow: palette.snow,
  lit: palette.lit,
  shade: palette.shade,
  litL: palette.litL,
  litR: palette.litR,
  shL: palette.shL,
  shR: palette.shR,
  fog: palette.fog,
  fogV: palette.fogV,
  fogL: palette.fogL,
  fogP: palette.fogP,
  hz: palette.hz,
  lk1: palette.lk1,
  lk2: palette.lk2,
  lkHi: palette.lkHi,
  st2: palette.st2,
  wDeep: palette.wDeep,
  wSh: palette.wSh,
  flowC: palette.flowC,
  flowO: palette.flowO,
  glintC: palette.glintC,
  glintO: palette.glintO,
  glintX: palette.glintX,
  cloudTop: palette.cloudTop,
  cloudBottom: palette.cloudBottom,
  overlayColour: palette.overlayColour,
  overlayAlpha: 0,
  overlayCentreAlpha: 0,
  overlayCentre: palette.overlayCentre,
  dayLife: palette.dayLife,
  fireflies: palette.fireflies,
  captionColour: palette.captionColour,
);

class _MistScene {
  _MistScene._({
    required this.year,
    required this.terrain,
    required this.plants,
    required this.layers,
    required this.atlas,
    required this.creatures,
    required this.rays,
    required this.viewport,
  });

  factory _MistScene.build(MeadowYear year) {
    final int seed = meadowSeed(_meadowKey, _leapYear);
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
    final MeadowViewport viewport = MeadowViewport.resolve(
      box: _wholeWorld,
      cover: false,
      focusX: terrain.sky.focusX,
    );
    final double density = viewport.scale;
    final MeadowPalette noon = MeadowPalette.from(
      sky: meadowNoon,
      morning: false,
      heavyShare: year.heavyShare,
    );
    final MeadowLayers layers =
        MeadowLayers(
            terrain: terrain,
            grass: grass,
            density: MeadowLayers.fitDensity(
              terrain: terrain,
              grass: grass,
              density: density,
              maxBytes: meadowLayerBudget,
            ),
          )
          ..recolour(noon)
          ..buildAll();
    return _MistScene._(
      year: year,
      terrain: terrain,
      plants: plants,
      layers: layers,
      atlas: MeadowPlantAtlas(plants, density: density)..buildAll(),
      creatures: MeadowCreatureArt.build(density: density),
      rays: MeadowRays(noon)..buildAll(),
      viewport: viewport,
    );
  }

  final MeadowYear year;
  final MeadowTerrain terrain;
  final MeadowPlants plants;
  final MeadowLayers layers;
  final MeadowPlantAtlas atlas;
  final MeadowCreatureArt creatures;
  final MeadowRays rays;
  final MeadowViewport viewport;

  MeadowStagePainter painter({
    required MeadowPalette palette,
    required MeadowWindow? heaviest,
    required bool animate,
    required double time,
  }) {
    layers
      ..recolour(palette)
      ..buildAll();
    rays.recolour(palette);
    return MeadowStagePainter(
      layers: layers,
      layersRevision: layers.revision,
      atlas: atlas,
      creatures: creatures,
      rays: rays,
      raysRevision: rays.revision,
      terrain: terrain,
      plants: plants,
      heaviest: heaviest,
      palette: palette,
      viewport: viewport,
      time: time,
      animate: animate,
      growthPoint: year.limit,
      mode: MeadowSceneMode.page,
    );
  }

  _RecordingCanvas record({
    required MeadowPalette palette,
    required MeadowWindow? heaviest,
  }) {
    final _RecordingCanvas canvas = _RecordingCanvas();
    painter(
      palette: palette,
      heaviest: heaviest,
      animate: true,
      time: 12,
    ).paint(canvas, _wholeWorld);
    return canvas;
  }

  Future<Uint8List> render({
    required MeadowPalette palette,
    required MeadowWindow? heaviest,
    required bool animate,
    required double time,
  }) async {
    final PictureRecorder recorder = PictureRecorder();
    painter(
      palette: palette,
      heaviest: heaviest,
      animate: animate,
      time: time,
    ).paint(Canvas(recorder), _wholeWorld);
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
    layers.dispose();
    atlas.dispose();
    creatures.dispose();
    rays.dispose();
  }
}

(Rect, int) _rectKey(_Call call) => (
  call.arguments[0]! as Rect,
  (call.arguments[1]! as Paint).color.toARGB32(),
);

List<_Call> _patchDraws(_RecordingCanvas misted, _RecordingCanvas clear) {
  final List<(Rect, int)> unmatched = <(Rect, int)>[
    for (final _Call call in clear.named(const <String>{'drawRect'}))
      _rectKey(call),
  ];
  return <_Call>[
    for (final _Call call in misted.named(const <String>{'drawRect'}))
      if (!unmatched.remove(_rectKey(call))) call,
  ];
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
  late _Scene scene;

  setUpAll(() {
    scene = _Scene.build();
  });

  tearDownAll(() {
    scene.dispose();
  });

  test('a 366-flower frame stays within the draw budget and draws no vector shapes', () {
    expect(scene.year.daysInYear, 366);
    expect(scene.plants.plants, hasLength(366));
    final Offset head = scene.plants.plants
        .firstWhere((MeadowPlant plant) => !plant.hidden)
        .heads
        .last;
    for (final (MeadowPalette palette, _Poses poses)
        in <(MeadowPalette, _Poses)>[
          (scene.noon, scene.dayPoses),
          (scene.midnight, scene.nightPoses),
        ]) {
      final _RecordingCanvas frame = scene.paint(
        time: 42.5,
        palette: palette,
        poses: poses,
        spot: head,
      );

      expect(frame.draws.length, lessThanOrEqualTo(_drawBudget));
      expect(frame.count('drawPath'), 0);
      expect(frame.count('drawPicture'), 0);
      expect(
        frame.draws.map((_Call call) => call.name).toSet(),
        everyElement(isIn(_imageAndGradientDraws)),
      );
      expect(frame.count('clipPath'), 0);
      expect(frame.count('clipRRect'), 0);
      expect(frame.count('saveLayer'), lessThanOrEqualTo(3));

      final int atlasCalls = frame.named(_atlasCalls).length;
      expect(atlasCalls, greaterThan(0));
      expect(atlasCalls, lessThanOrEqualTo(_atlasBudget));
      expect(
        scene.flowers(frame).keys.toList()..sort(),
        scene.visibleDays(scene.year.limit),
      );
    }
  });

  test('the water marks draw in plain colours inside one layer over the water '
      'tiles, masked once by the water', () {
    final List<Rect> tiles = <Rect>[
      for (final MeadowImage tile in scene.layers.water) tile.rect,
    ];
    expect(tiles, isNotEmpty);
    final Rect water = tiles.reduce((Rect a, Rect b) => a.expandToInclude(b));
    for (final (MeadowPalette palette, _Poses poses, bool glints)
        in <(MeadowPalette, _Poses, bool)>[
          (scene.noon, scene.dayPoses, true),
          (scene.midnight, scene.nightPoses, false),
        ]) {
      final _RecordingCanvas frame = scene.paint(
        time: 42.5,
        palette: palette,
        poses: poses,
      );
      final List<int> marks = <int>[
        for (int i = 0; i < frame.calls.length; i++)
          if (frame.calls[i].name == 'drawOval') i,
      ];
      if (glints) {
        expect(palette.glintO, greaterThan(0));
        expect(marks, isNotEmpty);
      }
      if (marks.isEmpty) {
        continue;
      }
      final List<(int, int)> holding = <(int, int)>[
        for (final (int, int) layer in frame.layers)
          if (layer.$1 < marks.first && marks.last < layer.$2) layer,
      ];
      expect(holding, hasLength(1));
      final (int open, int close) = holding.single;
      final Rect reach = <Rect>[
        for (final int mark in marks) _drawnOvalBounds(frame.calls[mark]),
      ].reduce((Rect a, Rect b) => a.expandToInclude(b)).inflate(1);
      expect(
        frame.calls[open].arguments[0],
        Rect.fromLTRB(
          water.left,
          water.top,
          math.min(water.right, reach.right),
          water.bottom,
        ),
      );
      for (final int mark in marks) {
        final Paint paint = frame.calls[mark].arguments[1]! as Paint;
        expect(paint.shader, isNull, reason: 'drawOval $mark');
        expect(paint.colorFilter, isNull, reason: 'drawOval $mark');
        expect(paint.blendMode, BlendMode.srcOver, reason: 'drawOval $mark');
      }
      final List<_Call> masks = <_Call>[
        for (int i = marks.last; i < close; i++)
          if (_masksWithDstIn(frame.calls[i])) frame.calls[i],
      ];
      expect(masks, hasLength(tiles.length));
      expect(<Rect>[
        for (final _Call mask in masks) mask.arguments[2]! as Rect,
      ], tiles);
    }
  });

  test('the sun rays draw as one baked image', () {
    expect(scene.noon.raysOpacity, greaterThan(0));
    final _RecordingCanvas frame = scene.paint(time: 42.5);

    expect(
      frame
          .named(const <String>{'drawVertices'})
          .where((_Call call) => call.arguments[1] == BlendMode.modulate),
      isEmpty,
    );
    final Image baked = scene.rays.image;
    final List<_Call> rays = <_Call>[
      for (final _Call call in frame.named(const <String>{'drawImageRect'}))
        if (identical(call.arguments[0], baked)) call,
    ];
    expect(rays, hasLength(1));
    expect(
      rays.single.arguments[1],
      Rect.fromLTWH(0, 0, baked.width.toDouble(), baked.height.toDouble()),
    );
    final Rect into = rays.single.arguments[2]! as Rect;
    final Offset sun = scene.noon.sunPosition;
    expect(into.center.dx, closeTo(sun.dx, 1e-9));
    expect(into.center.dy, closeTo(sun.dy, 1e-9));
    expect(into.width / 2, closeTo(meadowRaysReach, 1e-9));
    expect(into.height / 2, closeTo(meadowRaysReach, 1e-9));
  });

  test('days past the growth point are hidden and new days grow in', () {
    final _RecordingCanvas held = scene.paint(time: 12, growthPoint: 100);
    final List<int> shown = scene.flowers(held).keys.toList()..sort();
    expect(shown.where((int day) => day >= 100), isEmpty);
    expect(shown, scene.visibleDays(100));

    final MeadowPlant hundredth = scene.plants.plants.firstWhere(
      (MeadowPlant plant) => plant.dayIndex == 100,
    );
    expect(hundredth.hidden, isFalse);
    const double revealed = 20;
    double scaleAt(double time) {
      final _RecordingCanvas frame = scene.paint(
        time: time,
        growthPoint: 101,
        growAnimated: true,
        reveals: const <int, double>{100: revealed},
      );
      final Map<int, _Sprite> flowers = scene.flowers(frame);
      expect(flowers.keys.where((int day) => day > 100), isEmpty);
      return flowers[100]!.scale * scene.atlas.density;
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
    Map<int, _Sprite> flowersAt(double time) => scene.flowers(
      scene.paint(time: time, highlight: june, highlightSince: since),
    );

    final Map<int, _Sprite> easing = flowersAt(since + 0.1);
    final Map<int, _Sprite> settled = flowersAt(since + 0.35);

    expect(settled.keys.toList()..sort(), scene.visibleDays(scene.year.limit));
    for (final MapEntry<int, _Sprite> flower in settled.entries) {
      final bool inJune = flower.key >= june.first && flower.key <= june.last;
      expect(
        flower.value.alpha,
        closeTo(inJune ? 1 : meadowDimmedOpacity, 0.003),
        reason: 'day ${flower.key}',
      );
      if (!inJune) {
        expect(
          easing[flower.key]!.alpha,
          inExclusiveRange(meadowDimmedOpacity, 1),
        );
      }
    }
    expect(
      settled.keys.where((int day) => day >= june.first && day <= june.last),
      isNotEmpty,
    );
  });

  test("the mist's patches stack to the peak times the stretch's strength", () {
    expect(meadowNoon.night, closeTo(0, 0.002));
    expect(meadowMidnight.night, closeTo(1, 0.002));
    for (final (Mood mood, double mean, List<(SkyScene, double, double)> rows)
        in <(Mood, double, List<(SkyScene, double, double)>)>[
          (
            Mood.sad,
            -0.75,
            <(SkyScene, double, double)>[
              (meadowNoon, 0.2140, 0.700),
              (meadowMidnight, 0.3690, 0.900),
            ],
          ),
          (
            Mood.tired,
            -0.25,
            <(SkyScene, double, double)>[
              (meadowNoon, 0.1426, 0.537),
              (meadowMidnight, 0.2088, 0.690),
            ],
          ),
        ]) {
      final _MistScene mist = _MistScene.build(_stretchYear(mood));
      addTearDown(mist.dispose);
      final MeadowWindow heaviest = mist.year.heaviest!;
      expect(heaviest.first, _stretchFirst);
      expect(heaviest.last, _stretchLast);
      expect(heaviest.mean, closeTo(mean, 1e-9));
      expect(mist.year.limit, greaterThan(_stretchLast));
      for (final (SkyScene sky, double opacity, double stacked) in rows) {
        final MeadowPalette palette = MeadowPalette.from(
          sky: sky,
          morning: false,
          heavyShare: mist.year.heavyShare,
        );
        final List<_Call> patches = _patchDraws(
          mist.record(palette: palette, heaviest: heaviest),
          mist.record(palette: palette, heaviest: null),
        );
        final String reason = '$mood at night ${sky.night}';
        expect(patches, hasLength(5), reason: reason);
        for (final _Call patch in patches) {
          final double effective =
              (patch.arguments[1]! as Paint).color.a * palette.fog.a;
          expect(effective, closeTo(opacity, 0.002), reason: reason);
          expect(
            1 - math.pow(1 - effective, 5),
            closeTo(stacked, 0.002),
            reason: reason,
          );
        }
      }
    }
  });

  test(
    'blooms stay readable under the mist and the mist stays visible',
    () async {
      final _MistScene mist = _MistScene.build(_stretchYear(Mood.sad));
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
        final MeadowPalette palette = _withoutTint(
          MeadowPalette.from(
            sky: sky,
            morning: morning,
            heavyShare: mist.year.heavyShare,
          ),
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
