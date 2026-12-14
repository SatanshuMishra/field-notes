import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/render/meadow_paint_units.dart';
import 'package:field_notes/features/garden/render/meadow_stage_painter.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/meadow_pixels.dart';

const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);
const double _focusX = 700;
const double _pannedLeft = 250;
const double _checker = 5;
const int _ditherAllowance = 2;
const Color _checkerMoss = Color(0xFF6B7A5A);
const Color _checkerClay = Color(0xFF9A8470);

typedef _Window = ({
  String name,
  Size size,
  double ratio,
  bool cover,
  double? pan,
});

const _Window _phone = (
  name: 'phone',
  size: Size(411.4, 868.6),
  ratio: 2.625,
  cover: true,
  pan: null,
);
const _Window _pannedPhone = (
  name: 'panned phone',
  size: Size(411.4, 868.6),
  ratio: 2.625,
  cover: true,
  pan: _pannedLeft,
);
const List<_Window> _windows = <_Window>[
  _phone,
  _pannedPhone,
  (name: 'desktop', size: Size(1280, 800), ratio: 1, cover: true, pan: null),
  (name: '4K', size: Size(2560, 1440), ratio: 1.5, cover: true, pan: null),
  (
    name: 'fitted desktop',
    size: Size(1280, 800),
    ratio: 1,
    cover: false,
    pan: null,
  ),
];

MeadowViewport _viewportOf(_Window window) => MeadowViewport.resolve(
  box: window.size,
  cover: window.cover,
  pan: window.pan,
  focusX: _focusX,
);

Rect _visibleOf(MeadowViewport viewport, Size size) => Rect.fromPoints(
  viewport.toWorld(Offset.zero),
  viewport.toWorld(size.bottomRight(Offset.zero)),
).intersect(_world);

void _drawChecker(Canvas canvas) {
  final Paint moss = Paint()..color = _checkerMoss;
  final Paint clay = Paint()..color = _checkerClay;
  for (int row = 0; row * _checker < meadowWorldHeight; row++) {
    for (int column = 0; column * _checker < meadowWorldWidth; column++) {
      canvas.drawRect(
        Rect.fromLTWH(column * _checker, row * _checker, _checker, _checker),
        (row + column).isEven ? moss : clay,
      );
    }
  }
}

Future<Uint8List> _render(_Window window, void Function(Canvas) draw) async {
  final MeadowViewport viewport = _viewportOf(window);
  final PictureRecorder recorder = PictureRecorder();
  final Canvas canvas = Canvas(recorder)
    ..scale(window.ratio)
    ..translate(viewport.offset.dx, viewport.offset.dy)
    ..scale(viewport.scale)
    ..clipRect(_world);
  _drawChecker(canvas);
  draw(canvas);
  final Picture picture = recorder.endRecording();
  final Image image = await picture.toImage(
    (window.size.width * window.ratio).round(),
    (window.size.height * window.ratio).round(),
  );
  try {
    return await rgbaOf(image);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  test('the vignette leaves out only a stretch of its clear centre', () {
    for (final _Window window in <_Window>[_phone, _pannedPhone]) {
      final Rect visible = _visibleOf(_viewportOf(window), window.size);
      final Rect? gap = meadowVignetteGap(visible);

      expect(gap, isNotNull, reason: window.name);
      expect(gap!.left, visible.left, reason: window.name);
      expect(gap.right, visible.right, reason: window.name);
      expect(gap.height, greaterThan(0), reason: window.name);
      for (final Offset corner in <Offset>[
        gap.topLeft,
        gap.topRight,
        gap.bottomLeft,
        gap.bottomRight,
      ]) {
        final Offset from = corner - meadowVignetteCentre;
        final double x =
            from.dx / (meadowVignetteRadii.width * meadowVignetteClearStop);
        final double y =
            from.dy / (meadowVignetteRadii.height * meadowVignetteClearStop);
        expect(x * x + y * y, lessThan(1), reason: '${window.name} $corner');
      }
    }
  });

  test('the vignette keeps its full draw when the view reaches its shaded '
      'sides', () {
    expect(meadowVignetteGap(_world), isNull);
    expect(meadowVignetteGap(Rect.zero), isNull);
  });

  test('the trimmed vignette keeps every byte outside its gap and drops only '
      'dither inside it', () async {
    for (final _Window window in _windows) {
      final MeadowViewport viewport = _viewportOf(window);
      final Rect? gap = meadowVignetteGap(_visibleOf(viewport, window.size));
      final Rect? deviceGap = gap == null
          ? null
          : Rect.fromPoints(
              viewport.toLocal(gap.topLeft) * window.ratio,
              viewport.toLocal(gap.bottomRight) * window.ratio,
            );
      final Uint8List bare = await _render(window, (Canvas canvas) {});
      final Uint8List full = await _render(
        window,
        (Canvas canvas) => meadowDrawUnit(
          canvas,
          box: _world,
          centre: meadowVignetteCentre,
          radii: meadowVignetteRadii,
          paint: Paint()..shader = meadowVignetteShader,
        ),
      );
      final Uint8List trimmed = await _render(
        window,
        (Canvas canvas) =>
            paintMeadowVignette(canvas, viewport: viewport, size: window.size),
      );

      final int width = (window.size.width * window.ratio).round();
      final Rect? outer = deviceGap?.inflate(1);
      final Rect? inner = deviceGap?.deflate(1);
      int changedOutside = 0;
      int paintedInside = 0;
      int insideBytes = 0;
      int largest = 0;
      for (int i = 0; i < trimmed.length; i++) {
        final int pixel = i ~/ 4;
        final Offset centre = Offset(pixel % width + 0.5, pixel ~/ width + 0.5);
        final int difference = (trimmed[i] - full[i]).abs();
        if (difference > largest) {
          largest = difference;
        }
        if (difference != 0 && !(outer?.contains(centre) ?? false)) {
          changedOutside++;
        }
        if (inner?.contains(centre) ?? false) {
          insideBytes++;
          if (trimmed[i] != bare[i]) {
            paintedInside++;
          }
        }
      }

      expect(changedOutside, 0, reason: window.name);
      expect(paintedInside, 0, reason: window.name);
      expect(largest, lessThanOrEqualTo(_ditherAllowance), reason: window.name);
      if (gap != null) {
        expect(insideBytes, greaterThan(0), reason: window.name);
      }
    }
  });
}
