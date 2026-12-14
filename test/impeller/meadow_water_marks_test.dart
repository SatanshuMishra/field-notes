import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_layers.dart';
import 'package:field_notes/features/garden/render/meadow_water_marks.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';

const double _density = 1;
const double _scale = 1.5;
const double _rippleScale = 1.4;
const double _rippleOpacity = 0.8;
const Size _shoreMark = Size(80, 24);
const int _visibleAlpha = 2;

Rect _ovalOf(
  MeadowEllipse ellipse, {
  Offset shift = Offset.zero,
  double scale = 1,
}) => Rect.fromCenter(
  center: ellipse.centre + shift,
  width: ellipse.radiusX * 2 * scale,
  height: ellipse.radiusY * 2 * scale,
);

List<MeadowWaterMark> _noonMarks(
  MeadowGroundDressing ground,
  MeadowPalette noon,
  Rect shoreMark,
) {
  final Offset shift = Offset(noon.glintX, 0);
  final MeadowRipple ripple = ground.ripples.first;
  final MeadowFlowMark flow = ground.flows.first;
  return <MeadowWaterMark>[
    for (final MeadowGlint glint in ground.glints)
      MeadowWaterMark(
        oval: _ovalOf(glint.ellipse, shift: shift),
        colour: noon.glintC,
        opacity: noon.glintO,
      ),
    MeadowWaterMark(
      oval: _ovalOf(ripple.ellipse, scale: _rippleScale),
      colour: noon.flowC,
      opacity: _rippleOpacity,
      stroke: MeadowRipple.strokeWidth * _rippleScale,
    ),
    MeadowWaterMark(
      oval: _ovalOf(flow.ellipse),
      colour: noon.flowC,
      opacity: noon.flowO,
    ),
    MeadowWaterMark(oval: shoreMark, colour: noon.glintC, opacity: 1),
  ];
}

Future<Uint8List> _render(void Function(Canvas canvas) draw) async {
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder)..scale(_scale);
  draw(canvas);
  final Image image = await recorder.endRecording().toImage(
    (meadowWorldWidth * _scale).round(),
    (meadowWorldHeight * _scale).round(),
  );
  final Uint8List rgba = await rgbaOf(image);
  image.dispose();
  return rgba;
}

const Size _phoneWindow = Size(411.4, 868.6);
const double _phoneRatio = 2.625;
const double _phoneFocusX = 700;
const double _checker = 5;
const Color _checkerDark = Color(0xFF4A5560);
const Color _checkerLight = Color(0xFF7C8578);
const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);

(MeadowLayers, MeadowGroundDressing) _builtLayers(MeadowPalette palette) {
  final int seed = meadowSeed(20280229, meadowPixelsYear);
  final MeadowTerrain terrain = buildMeadowTerrain(
    seed: seed,
    year: meadowPixelsLeapYear(),
  );
  final MeadowLayers layers = MeadowLayers(
    terrain: terrain,
    grass: buildMeadowGrass(seed: seed, terrain: terrain),
    density: _density,
  );
  addTearDown(layers.dispose);
  layers
    ..recolour(palette)
    ..buildAll();
  return (layers, terrain.ground);
}

Rect _unionOf(List<MeadowImage> water) => water
    .map((MeadowImage tile) => tile.rect)
    .reduce((Rect a, Rect b) => a.expandToInclude(b));

MeadowWaterMark _markAbove(Rect wet, MeadowPalette palette) => MeadowWaterMark(
  oval: Rect.fromLTWH(wet.center.dx, wet.top - 40, 30, 10),
  colour: palette.glintC,
  opacity: 1,
);

void _paintChecker(Canvas canvas) {
  final Paint dark = Paint()..color = _checkerDark;
  final Paint light = Paint()..color = _checkerLight;
  for (int column = 0; column * _checker < meadowWorldWidth; column++) {
    for (int row = 0; row * _checker < meadowWorldHeight; row++) {
      canvas.drawRect(
        Rect.fromLTWH(column * _checker, row * _checker, _checker, _checker),
        (column + row).isEven ? dark : light,
      );
    }
  }
}

void _paintOverWholeWater(
  Canvas canvas,
  List<MeadowWaterMark> marks,
  MeadowLayers layers,
) {
  canvas.saveLayer(_unionOf(layers.water), Paint());
  for (final MeadowWaterMark mark in marks) {
    final double? stroke = mark.stroke;
    canvas.drawOval(
      mark.oval,
      Paint()
        ..color = mark.shade
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = stroke ?? 0,
    );
  }
  layers.maskToWater(canvas);
  canvas.restore();
}

Future<Uint8List> _renderStage(
  Size pixels,
  void Function(Canvas canvas) transform,
  void Function(Canvas canvas) draw,
) async {
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  transform(canvas);
  canvas.clipRect(_world);
  _paintChecker(canvas);
  draw(canvas);
  final Image image = await recorder.endRecording().toImage(
    pixels.width.round(),
    pixels.height.round(),
  );
  final Uint8List rgba = await rgbaOf(image);
  image.dispose();
  return rgba;
}

int _differingBytes(Uint8List a, Uint8List b) {
  expect(a.length, b.length);
  int differing = 0;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      differing++;
    }
  }
  return differing;
}

void main() {
  test('the water-mark layer keeps the water corner and ends where the marks '
      'end', () {
    final MeadowPalette noon = meadowPixelsPalettes(
      meadowPixelsLeapYear(),
    )['noon']!;
    final (MeadowLayers layers, MeadowGroundDressing ground) = _builtLayers(
      noon,
    );
    final List<MeadowImage> water = layers.water;
    final Rect wet = _unionOf(water);
    final List<MeadowWaterMark> marks =
        _noonMarks(
              ground,
              noon,
              Rect.fromCenter(
                center: wet.topCenter,
                width: _shoreMark.width,
                height: _shoreMark.height,
              ),
            )
            .where(
              (MeadowWaterMark mark) =>
                  mark.bounds.right < wet.center.dx &&
                  mark.bounds.bottom < wet.bottom,
            )
            .toList();
    expect(marks, isNotEmpty);
    final Rect reach = marks
        .map((MeadowWaterMark mark) => mark.bounds)
        .reduce((Rect a, Rect b) => a.expandToInclude(b))
        .inflate(1);

    final Rect bounds = meadowWaterMarkLayerBounds(marks, water)!;

    expect(bounds.left, wet.left);
    expect(bounds.top, wet.top);
    expect(bounds.right, reach.right);
    expect(bounds.bottom, wet.bottom);
    expect(bounds.width, lessThan(wet.width));
  });

  test('the water-mark layer is skipped when no mark reaches the water', () {
    final MeadowPalette noon = meadowPixelsPalettes(
      meadowPixelsLeapYear(),
    )['noon']!;
    final List<MeadowImage> water = _builtLayers(noon).$1.water;

    expect(
      meadowWaterMarkLayerBounds(<MeadowWaterMark>[
        _markAbove(_unionOf(water), noon),
      ], water),
      isNull,
    );
    expect(meadowWaterMarkLayerBounds(<MeadowWaterMark>[], water), isNull);
  });

  test(
    'bounded water marks render the same bytes as the whole-water layer',
    () async {
      final MeadowYear year = meadowPixelsLeapYear();
      final Map<String, MeadowPalette> palettes = <String, MeadowPalette>{
        ...meadowPixelsPalettes(year),
        'dawn': meadowPixelsPaletteAt(
          DateTime.utc(meadowPixelsYear, 6, 21, 11, 30),
          year,
        ),
      };
      final MeadowViewport phone = MeadowViewport.resolve(
        box: _phoneWindow,
        cover: true,
        focusX: _phoneFocusX,
      );
      final Map<String, (Size, void Function(Canvas))> views =
          <String, (Size, void Function(Canvas))>{
            'phone': (
              _phoneWindow * _phoneRatio,
              (Canvas canvas) => canvas
                ..scale(_phoneRatio)
                ..translate(phone.offset.dx, phone.offset.dy)
                ..scale(phone.scale),
            ),
            'whole': (
              const Size(meadowWorldWidth, meadowWorldHeight) * _scale,
              (Canvas canvas) => canvas.scale(_scale),
            ),
          };
      for (final MapEntry<String, MeadowPalette> entry in palettes.entries) {
        final MeadowPalette palette = entry.value;
        final (MeadowLayers layers, MeadowGroundDressing ground) = _builtLayers(
          palette,
        );
        final Rect wet = _unionOf(layers.water);
        final MeadowWaterMark above = _markAbove(wet, palette);
        final List<MeadowWaterMark> marks = <MeadowWaterMark>[
          ..._noonMarks(
            ground,
            palette,
            Rect.fromCenter(
              center: wet.topCenter,
              width: _shoreMark.width,
              height: _shoreMark.height,
            ),
          ),
          above,
        ];
        for (final MapEntry<String, (Size, void Function(Canvas))> view
            in views.entries) {
          final (Size pixels, void Function(Canvas) transform) = view.value;
          final Uint8List bounded = await _renderStage(
            pixels,
            transform,
            (Canvas canvas) =>
                paintMeadowWaterMarks(canvas, marks: marks, layers: layers),
          );
          final Uint8List previous = await _renderStage(
            pixels,
            transform,
            (Canvas canvas) => _paintOverWholeWater(canvas, marks, layers),
          );
          expect(
            _differingBytes(bounded, previous),
            0,
            reason: '${entry.key} ${view.key}',
          );
          final Uint8List unreached = await _renderStage(
            pixels,
            transform,
            (Canvas canvas) => paintMeadowWaterMarks(
              canvas,
              marks: <MeadowWaterMark>[above],
              layers: layers,
            ),
          );
          final Uint8List checker = await _renderStage(
            pixels,
            transform,
            (Canvas canvas) {},
          );
          expect(
            _differingBytes(unreached, checker),
            0,
            reason: '${entry.key} ${view.key}',
          );
        }
      }
    },
  );

  test('the water sparkles are drawn in one pass and show only where the water '
      'is', () async {
    final MeadowYear year = meadowPixelsLeapYear();
    final int seed = meadowSeed(20280229, meadowPixelsYear);
    final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
    final MeadowLayers layers = MeadowLayers(
      terrain: terrain,
      grass: buildMeadowGrass(seed: seed, terrain: terrain),
      density: _density,
    );
    addTearDown(layers.dispose);
    final MeadowPalette noon = meadowPixelsPalettes(year)['noon']!;
    expect(noon.glintO, greaterThan(0));
    layers
      ..recolour(noon)
      ..buildAll();
    final List<MeadowImage> water = layers.water;
    expect(water, isNotEmpty);
    final Rect uppermost = water
        .map((MeadowImage tile) => tile.rect)
        .reduce((Rect a, Rect b) => a.top <= b.top ? a : b);
    final Rect shoreMark = Rect.fromCenter(
      center: uppermost.topCenter,
      width: _shoreMark.width,
      height: _shoreMark.height,
    );
    final List<MeadowWaterMark> marks = _noonMarks(
      terrain.ground,
      noon,
      shoreMark,
    );
    expect(marks.length, greaterThan(10));

    final Uint8List sparkles = await _render(
      (Canvas canvas) =>
          paintMeadowWaterMarks(canvas, marks: marks, layers: layers),
    );
    final Uint8List lake = await _render((Canvas canvas) {
      final Paint sampled = Paint()..filterQuality = FilterQuality.low;
      for (final MeadowImage tile in water) {
        canvas.drawImageRect(tile.image, tile.source, tile.rect, sampled);
      }
    });
    expect(sparkles.length, lake.length);

    final int width = (meadowWorldWidth * _scale).round();
    final int shoreRow = (uppermost.top * _scale).floor();
    int sparkling = 0;
    int offWater = 0;
    int belowShore = 0;
    int aboveShore = 0;
    for (int i = 0; i < sparkles.length; i += 4) {
      if (sparkles[i + 3] <= _visibleAlpha) {
        continue;
      }
      sparkling++;
      if (lake[i + 3] == 0) {
        offWater++;
      }
      final int pixel = i ~/ 4;
      final double x = (pixel % width) / _scale;
      final int row = pixel ~/ width;
      if (x >= shoreMark.left && x <= shoreMark.right) {
        if (row < shoreRow) {
          aboveShore++;
        } else if (row <= ((shoreMark.bottom) * _scale).ceil()) {
          belowShore++;
        }
      }
    }
    printOnFailure(
      'sparkling $sparkling offWater $offWater above $aboveShore '
      'below $belowShore',
    );
    expect(sparkling, greaterThan(500));
    expect(offWater, 0);
    expect(belowShore, greaterThan(0));
    expect(aboveShore, 0);
  });
}
