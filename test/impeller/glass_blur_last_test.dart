import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/design/glass/glass.dart';

const double _pixelRatio = 2.625;
const Size _window = Size(411.4, 868.6);
const double _cell = 5;
const double _panelMargin = 1;
const int _interiorTolerance = 12;
const double _previousSaturation = 1.6;
const double _previousSigma = 18;

const List<Rect> _onboardingPanels = <Rect>[
  Rect.fromLTWH(6, 32.4, 48, 48),
  Rect.fromLTWH(98.7, 40.4, 214, 32),
  Rect.fromLTWH(351.6, 36.4, 51.9, 44),
  Rect.fromLTWH(12, 708.9, 327.4, 75.7),
  Rect.fromLTWH(347.4, 720.7, 52, 52),
  Rect.fromLTWH(12, 812.6, 48, 48),
  Rect.fromLTWH(351.4, 812.6, 48, 48),
];

const List<Color> _meadowAroundGlass = <Color>[
  Color(0xFF686838),
  Color(0xFF98A858),
  Color(0xFF787848),
  Color(0xFF787878),
  Color(0xFF88A858),
  Color(0xFF285868),
  Color(0xFF885838),
  Color(0xFF285858),
  Color(0xFF585828),
  Color(0xFF284858),
  Color(0xFF584828),
  Color(0xFF887878),
];

const Key _sceneKey = Key('glass-blur-last-scene');

final class _MeadowChecker extends CustomPainter {
  const _MeadowChecker();

  @override
  void paint(Canvas canvas, Size size) {
    final int columns = (size.width / _cell).ceil();
    final int rows = (size.height / _cell).ceil();
    final Paint paint = Paint();
    for (int column = 0; column < columns; column++) {
      for (int row = 0; row < rows; row++) {
        paint.color =
            _meadowAroundGlass[(column * 5 + row * 7) %
                _meadowAroundGlass.length];
        canvas.drawRect(
          Rect.fromLTWH(column * _cell, row * _cell, _cell, _cell),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MeadowChecker oldDelegate) => false;
}

BorderRadius _pillOf(Rect panel) =>
    BorderRadius.circular(math.min(panel.width, panel.height) / 2);

List<double> _saturationMatrix(double s) => <double>[
  0.213 + 0.787 * s,
  0.715 - 0.715 * s,
  0.072 - 0.072 * s,
  0,
  0,
  0.213 - 0.213 * s,
  0.715 + 0.285 * s,
  0.072 - 0.072 * s,
  0,
  0,
  0.213 - 0.213 * s,
  0.715 - 0.715 * s,
  0.072 + 0.928 * s,
  0,
  0,
  0,
  0,
  0,
  1,
  0,
];

final ui.ImageFilter _saturationFirst = ui.ImageFilter.compose(
  outer: ColorFilter.matrix(_saturationMatrix(_previousSaturation)),
  inner: ui.ImageFilter.blur(sigmaX: _previousSigma, sigmaY: _previousSigma),
);

Widget _shippedPanel(Rect panel) => GlassSurface(
  tone: GlassTone.scene,
  borderRadius: _pillOf(panel),
  child: const SizedBox.expand(),
);

Widget _saturationFirstPanel(Rect panel) {
  final BorderRadius radius = _pillOf(panel);
  const GlassColors colors = GlassColors.scene;
  final BoxBorder edge = Border.all(
    color: colors.border,
    width: glassBorderWidth,
  );
  return CustomPaint(
    foregroundPainter: GlassShadowPainter(
      shadows: colors.shadows,
      borderRadius: radius,
    ),
    child: ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: _saturationFirst,
        child: Opacity(
          opacity: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.tint,
              border: edge,
              borderRadius: radius,
            ),
            child: CustomPaint(
              painter: GlassHighlightPainter(
                color: colors.highlight,
                borderRadius: radius,
                insets: edge.dimensions.resolve(TextDirection.ltr),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    ),
  );
}

final class _Frame {
  const _Frame({required this.width, required this.height, required this.rgba});

  final int width;
  final int height;
  final Uint8List rgba;
}

Future<_Frame> _render(
  WidgetTester tester,
  Widget Function(Rect panel) panelOf,
) async {
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _sceneKey,
        child: SizedBox.fromSize(
          size: _window,
          child: Stack(
            children: <Widget>[
              const Positioned.fill(
                child: CustomPaint(painter: _MeadowChecker()),
              ),
              for (final Rect panel in _onboardingPanels)
                Positioned.fromRect(rect: panel, child: panelOf(panel)),
            ],
          ),
        ),
      ),
    ),
  );
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_sceneKey));
  final _Frame? frame = await tester.runAsync<_Frame>(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _pixelRatio);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      if (data == null) {
        throw StateError('the glass scene could not be read back');
      }
      return _Frame(
        width: image.width,
        height: image.height,
        rgba: data.buffer.asUint8List(),
      );
    } finally {
      image.dispose();
    }
  });
  return frame!;
}

bool _nearGlass(int x, int y) {
  final Offset centre = Offset(
    (x + 0.5) / _pixelRatio,
    (y + 0.5) / _pixelRatio,
  );
  return _onboardingPanels.any(
    (Rect panel) => panel.inflate(_panelMargin).contains(centre),
  );
}

void main() {
  testWidgets(
    'blurring the glass last keeps the onboarding meadow and nearly all of '
    'the glass as the saturation-first order drew them',
    (WidgetTester tester) async {
      tester.view.physicalSize = _window * _pixelRatio;
      tester.view.devicePixelRatio = _pixelRatio;
      addTearDown(tester.view.reset);

      final _Frame shipped = await _render(tester, _shippedPanel);
      final _Frame previous = await _render(tester, _saturationFirstPanel);

      expect(shipped.width, previous.width);
      expect(shipped.height, previous.height);

      int changedOutside = 0;
      int worstInside = 0;
      for (int y = 0; y < shipped.height; y++) {
        for (int x = 0; x < shipped.width; x++) {
          final int offset = (y * shipped.width + x) * 4;
          int worst = 0;
          for (int channel = 0; channel < 4; channel++) {
            worst = math.max(
              worst,
              (shipped.rgba[offset + channel] - previous.rgba[offset + channel])
                  .abs(),
            );
          }
          if (_nearGlass(x, y)) {
            worstInside = math.max(worstInside, worst);
          } else if (worst > 0) {
            changedOutside++;
          }
        }
      }

      printOnFailure(
        'changed outside the glass: $changedOutside, '
        'worst inside the glass: $worstInside',
      );
      expect(changedOutside, 0, reason: 'no pixel outside the glass moves');
      expect(
        worstInside,
        lessThanOrEqualTo(_interiorTolerance),
        reason: 'the glass moves at most $_interiorTolerance of 255',
      );
    },
  );
}
