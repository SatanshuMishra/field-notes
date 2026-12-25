import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/glass/glass.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const double _ratio = 2.625;
const Size _window = Size(400, 640);
const double _halfFaded = 0.5;
const double _opaque = 1;
const double _shadeTop = 120;
const LinearGradient _translucentShade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: <Color>[Color(0x0014100A), Color(0x9914100A)],
);
const Key _boundaryKey = ValueKey<String>('sampling-boundary');
const Key _regionKey = ValueKey<String>('sampling-region');
const int _acceptedChannelDelta = 6;
const double _cell = 5;

const List<Color> _palette = <Color>[
  Color(0xFFE4572E),
  Color(0xFF17BEBB),
  Color(0xFFFFC914),
  Color(0xFF2E282A),
  Color(0xFF76B041),
  Color(0xFF3F88C5),
  Color(0xFFD7263D),
  Color(0xFFF2F2F2),
];

class _DetailedBackdrop extends CustomPainter {
  const _DetailedBackdrop();

  @override
  void paint(Canvas canvas, Size size) {
    for (int row = 0; row * _cell < size.height; row++) {
      for (int column = 0; column * _cell < size.width; column++) {
        canvas.drawRect(
          Rect.fromLTWH(column * _cell, row * _cell, _cell, _cell),
          Paint()..color = _palette[(column * 3 + row * 5) % _palette.length],
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DetailedBackdrop oldDelegate) => false;
}

class _Panel {
  const _Panel(this.rect, this.radius);

  final Rect rect;
  final double radius;
}

Widget _glass(_Panel panel, Offset origin) {
  return Positioned(
    left: panel.rect.left - origin.dx,
    top: panel.rect.top - origin.dy,
    width: panel.rect.width,
    height: panel.rect.height,
    child: GlassSurface(
      tone: GlassTone.scene,
      borderRadius: BorderRadius.circular(panel.radius),
      child: const SizedBox.expand(),
    ),
  );
}

Widget _scene({
  required List<_Panel> panels,
  required double? reach,
  Rect? block,
  double? fade,
}) {
  final Rect cluster = panels
      .map((_Panel panel) => panel.rect)
      .reduce((Rect a, Rect b) => a.expandToInclude(b));
  final Widget placedCluster = Positioned.fromRect(
    rect: cluster,
    child: reach == null
        ? _clusterPanels(panels, cluster)
        : GlassSamplingRegion(
            key: _regionKey,
            reach: reach,
            child: _clusterPanels(panels, cluster),
          ),
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: _boundaryKey,
        child: SizedBox.fromSize(
          size: _window,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              const Positioned.fill(
                child: CustomPaint(painter: _DetailedBackdrop()),
              ),
              if (block != null)
                Positioned.fromRect(
                  rect: block,
                  child: const ColoredBox(color: Color(0xFFFFFFFF)),
                ),
              if (fade == null)
                placedCluster
              else
                Positioned.fill(
                  child: Opacity(
                    opacity: fade,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        const Positioned(
                          left: 0,
                          top: _shadeTop,
                          right: 0,
                          bottom: 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: _translucentShade,
                            ),
                          ),
                        ),
                        placedCluster,
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

Widget _clusterPanels(List<_Panel> panels, Rect cluster) {
  return Stack(
    clipBehavior: Clip.none,
    children: <Widget>[
      for (final _Panel panel in panels) _glass(panel, cluster.topLeft),
    ],
  );
}

Future<Uint8List> _render(WidgetTester tester, Widget scene) async {
  await tester.pumpWidget(scene);
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_boundaryKey));
  final Uint8List? pixels = await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _ratio);
    try {
      final ByteData? data = await image.toByteData();
      if (data == null) {
        throw StateError('the rendered glass scene gave no pixels');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  });
  if (pixels == null) {
    throw StateError('rendering the glass scene did not finish');
  }
  return pixels;
}

int _changedPixels(Uint8List a, Uint8List b) {
  int changed = 0;
  for (int row = 0; row < _rows; row++) {
    for (int column = 0; column < _columns; column++) {
      if (_worstDelta(a, b, column, row) > 0) {
        changed++;
      }
    }
  }
  return changed;
}

int get _columns => (_window.width * _ratio).ceil();
int get _rows => (_window.height * _ratio).ceil();

Offset _centreOf(int column, int row) =>
    Offset((column + 0.5) / _ratio, (row + 0.5) / _ratio);

int _worstDelta(Uint8List a, Uint8List b, int column, int row) {
  final int start = (row * _columns + column) * 4;
  int worst = 0;
  for (int channel = 0; channel < 4; channel++) {
    final int delta = (a[start + channel] - b[start + channel]).abs();
    if (delta > worst) {
      worst = delta;
    }
  }
  return worst;
}

void _useWindow(WidgetTester tester) {
  tester.view.devicePixelRatio = _ratio;
  tester.view.physicalSize = _window * _ratio;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'glass inside a sampling region ignores content outside the region',
    (WidgetTester tester) async {
      _useWindow(tester);
      const _Panel panel = _Panel(Rect.fromLTWH(40, 40, 120, 60), 16);
      const double reach = 4;
      final Rect region = glassSamplingBounds(
        panel.rect,
        devicePixelRatio: _ratio,
        reach: reach,
      );
      final Rect block = Rect.fromLTWH(
        panel.rect.center.dx - 20,
        region.bottom + 2,
        40,
        12,
      );
      expect(block.top - panel.rect.bottom, lessThan(glassBlurSigma * 3));

      final Uint8List openPlain = await _render(
        tester,
        _scene(panels: const <_Panel>[panel], reach: null),
      );
      final Uint8List openBlock = await _render(
        tester,
        _scene(panels: const <_Panel>[panel], reach: null, block: block),
      );
      final Uint8List regionPlain = await _render(
        tester,
        _scene(panels: const <_Panel>[panel], reach: reach),
      );
      final Uint8List regionBlock = await _render(
        tester,
        _scene(panels: const <_Panel>[panel], reach: reach, block: block),
      );
      expect(
        tester
            .renderObject<RenderGlassSamplingRegion>(find.byKey(_regionKey))
            .lastPaintedRegion,
        region,
      );

      int brightenedWithoutRegion = 0;
      int changedInsideRegion = 0;
      final Rect nearEdge = Rect.fromLTRB(
        panel.rect.left,
        panel.rect.bottom - 12,
        panel.rect.right,
        panel.rect.bottom,
      );
      for (int row = 0; row < _rows; row++) {
        for (int column = 0; column < _columns; column++) {
          final Offset centre = _centreOf(column, row);
          if (!panel.rect.contains(centre)) {
            continue;
          }
          final int start = (row * _columns + column) * 4;
          if (nearEdge.contains(centre) &&
              openBlock[start] - openPlain[start] > _acceptedChannelDelta) {
            brightenedWithoutRegion++;
          }
          if (_worstDelta(regionPlain, regionBlock, column, row) > 0) {
            changedInsideRegion++;
          }
        }
      }
      expect(brightenedWithoutRegion, greaterThan(0));
      expect(changedInsideRegion, 0);
    },
  );

  testWidgets(
    'glass in a shipped sampling region matches glass without one outside the panels and within 6 of 255 inside',
    (WidgetTester tester) async {
      _useWindow(tester);
      await _expectRegionKeepsThePixels(tester, fade: null);
    },
  );

  testWidgets(
    'glass in a sampling region inside a fading layer leaves the translucent content around the panels unchanged',
    (WidgetTester tester) async {
      _useWindow(tester);
      final Uint8List withRegion = await _render(
        tester,
        _scene(
          panels: _shippedPanels,
          reach: glassSamplingReach,
          fade: _halfFaded,
        ),
      );
      expect(
        tester
            .renderObject<RenderGlassSamplingRegion>(find.byKey(_regionKey))
            .lastPaintedRegion,
        isNull,
        reason: 'a region inside a translucent layer widens its offscreen',
      );
      final Uint8List withoutRegion = await _render(
        tester,
        _scene(panels: _shippedPanels, reach: null, fade: _halfFaded),
      );
      expect(_changedPixels(withRegion, withoutRegion), 0);

      await _expectRegionKeepsThePixels(tester, fade: _opaque);
    },
  );
}

const List<_Panel> _shippedPanels = <_Panel>[
  _Panel(Rect.fromLTWH(24.3, 151.7, 180, 48), 24),
  _Panel(Rect.fromLTWH(260.1, 151.7, 48, 48), 24),
];

Future<void> _expectRegionKeepsThePixels(
  WidgetTester tester, {
  required double? fade,
}) async {
  final Uint8List withRegion = await _render(
    tester,
    _scene(panels: _shippedPanels, reach: glassSamplingReach, fade: fade),
  );
  expect(
    tester
        .renderObject<RenderGlassSamplingRegion>(find.byKey(_regionKey))
        .lastPaintedRegion,
    isNotNull,
    reason: 'the region drew nothing to compare',
  );
  final Uint8List withoutRegion = await _render(
    tester,
    _scene(panels: _shippedPanels, reach: null, fade: fade),
  );

  expect(withRegion.length, withoutRegion.length);
  int changedOutside = 0;
  int worst = 0;
  for (int row = 0; row < _rows; row++) {
    for (int column = 0; column < _columns; column++) {
      final int delta = _worstDelta(withRegion, withoutRegion, column, row);
      if (delta > worst) {
        worst = delta;
      }
      final Offset centre = _centreOf(column, row);
      final bool nearPanel = _shippedPanels.any(
        (_Panel panel) => panel.rect.inflate(1).contains(centre),
      );
      if (!nearPanel && delta > 0) {
        changedOutside++;
      }
    }
  }
  printOnFailure('changed outside $changedOutside, worst $worst');
  expect(changedOutside, 0);
  expect(worst, lessThanOrEqualTo(_acceptedChannelDelta));
}
