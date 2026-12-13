import 'package:field_notes/design/glass/glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _gridTolerance = 1e-6;
const Key _boxKey = ValueKey<String>('sampled-box');
const Size _boxSize = Size(50, 40);
const EdgeInsets _outerPadding = EdgeInsets.only(left: 20, top: 50);

bool _onGrid(double edge, double devicePixelRatio) {
  final double physical = edge * devicePixelRatio;
  final double nearest =
      (physical / glassSamplingGrid).roundToDouble() * glassSamplingGrid;
  return (physical - nearest).abs() <= _gridTolerance;
}

void _expectOnGrid(Rect region, double devicePixelRatio) {
  for (final double edge in <double>[
    region.left,
    region.top,
    region.right,
    region.bottom,
  ]) {
    expect(
      _onGrid(edge, devicePixelRatio),
      isTrue,
      reason: '$edge x $devicePixelRatio is off the grid',
    );
  }
}

Widget _placedRegion(Offset windowTopLeft) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Padding(
      padding: _outerPadding,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: windowTopLeft.dx - _outerPadding.left,
            top: windowTopLeft.dy - _outerPadding.top,
            child: const GlassSamplingRegion(
              child: SizedBox(key: _boxKey, width: 50, height: 40),
            ),
          ),
        ],
      ),
    ),
  );
}

Iterable<ClipRectLayer> _clipsAboveBackdrops(WidgetTester tester) => tester
    .layers
    .whereType<ClipRectLayer>()
    .where((ClipRectLayer clip) => clip.firstChild is BackdropFilterLayer);

void main() {
  test('a sampling region grows the cluster by its reach and snaps each edge outward to the 32 pixel grid', () {
    const double ratio = 2.625;
    const Rect area = Rect.fromLTWH(37.3, 101.7, 50, 40);
    final Rect grown = area.inflate(70);

    final Rect region = glassSamplingBounds(area, devicePixelRatio: ratio);

    _expectOnGrid(region, ratio);
    expect(region.left, lessThanOrEqualTo(grown.left));
    expect(region.top, lessThanOrEqualTo(grown.top));
    expect(region.right, greaterThanOrEqualTo(grown.right));
    expect(region.bottom, greaterThanOrEqualTo(grown.bottom));
    expect((grown.left - region.left) * ratio, lessThan(glassSamplingGrid));
    expect((grown.top - region.top) * ratio, lessThan(glassSamplingGrid));
    expect((region.right - grown.right) * ratio, lessThan(glassSamplingGrid));
    expect((region.bottom - grown.bottom) * ratio, lessThan(glassSamplingGrid));
  });

  test('an area already on the grid grows by exactly its reach', () {
    final Rect region = glassSamplingBounds(
      const Rect.fromLTRB(86, 86, 202, 218),
      devicePixelRatio: 2,
    );

    expect(region, const Rect.fromLTRB(16, 16, 272, 288));
  });

  testWidgets(
    'a sampling region paints its clip on the window grid wherever it sits',
    (WidgetTester tester) async {
      const double ratio = 2.625;
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = const Size(400 * ratio, 600 * ratio);
      addTearDown(tester.view.reset);

      for (final Offset topLeft in const <Offset>[
        Offset(37.3, 101.7),
        Offset(61.9, 230.05),
      ]) {
        await tester.pumpWidget(_placedRegion(topLeft));

        final Rect box = tester.getRect(find.byKey(_boxKey));
        expect(box.topLeft.dx, moreOrLessEquals(topLeft.dx));
        expect(box.topLeft.dy, moreOrLessEquals(topLeft.dy));
        final RenderGlassSamplingRegion region = tester
            .renderObject<RenderGlassSamplingRegion>(
              find.byType(GlassSamplingRegion),
            );
        final Rect? painted = region.lastPaintedRegion;
        expect(painted, glassSamplingBounds(box, devicePixelRatio: ratio));
        _expectOnGrid(painted!, ratio);
        expect(
          _clipsAboveBackdrops(tester).map(
            (ClipRectLayer clip) =>
                ((clip.clipRect!.size - painted.size) as Offset).distance <
                _gridTolerance,
          ),
          contains(true),
        );
      }
    },
  );

  testWidgets(
    'a sampling region that would be taller than half the window draws nothing until the window grows',
    (WidgetTester tester) async {
      const double ratio = 2.625;
      const Offset topLeft = Offset(37.3, 101.7);
      tester.view.devicePixelRatio = ratio;
      addTearDown(tester.view.reset);

      tester.view.physicalSize = const Size(600 * ratio, 300 * ratio);
      await tester.pumpWidget(_placedRegion(topLeft));
      final Rect box = tester.getRect(find.byKey(_boxKey));
      expect(box, rectMoreOrLessEquals(topLeft & _boxSize));
      final Rect wouldPaint = glassSamplingBounds(box, devicePixelRatio: ratio);
      expect(wouldPaint.height, greaterThan(300 / 2));
      final RenderGlassSamplingRegion region = tester
          .renderObject<RenderGlassSamplingRegion>(
            find.byType(GlassSamplingRegion),
          );
      expect(region.enabled, isTrue);
      expect(region.lastPaintedRegion, isNull);
      expect(_clipsAboveBackdrops(tester), isEmpty);

      tester.view.physicalSize = const Size(400 * ratio, 600 * ratio);
      await tester.pump();
      expect(
        tester.getRect(find.byKey(_boxKey)),
        rectMoreOrLessEquals(topLeft & _boxSize),
      );
      expect(region.lastPaintedRegion, wouldPaint);
      expect(_clipsAboveBackdrops(tester), isNotEmpty);
    },
  );

  testWidgets(
    'a sampling region inside a translucent layer draws nothing until the layer turns opaque',
    (WidgetTester tester) async {
      const double ratio = 2.625;
      const Offset topLeft = Offset(37.3, 101.7);
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = const Size(400 * ratio, 600 * ratio);
      addTearDown(tester.view.reset);
      final AnimationController fade = AnimationController(
        vsync: const TestVSync(),
        value: 1,
      );
      addTearDown(fade.dispose);

      Widget faded(double opacity) => Opacity(
        opacity: opacity,
        child: FadeTransition(opacity: fade, child: _placedRegion(topLeft)),
      );

      await tester.pumpWidget(faded(1));
      final RenderGlassSamplingRegion region = tester
          .renderObject<RenderGlassSamplingRegion>(
            find.byType(GlassSamplingRegion),
          );
      final Rect drawn = glassSamplingBounds(
        topLeft & _boxSize,
        devicePixelRatio: ratio,
      );
      expect(region.lastPaintedRegion, rectMoreOrLessEquals(drawn));

      for (final (double opacity, double fadeValue) translucent
          in const <(double, double)>[(0.5, 1), (1, 0.25)]) {
        fade.value = translucent.$2;
        await tester.pumpWidget(faded(translucent.$1));
        expect(region.lastPaintedRegion, isNull);
        expect(_clipsAboveBackdrops(tester), isNotEmpty);

        fade.value = 1;
        await tester.pumpWidget(faded(1));
        expect(region.lastPaintedRegion, rectMoreOrLessEquals(drawn));
      }
      expect(
        tester.getRect(find.byKey(_boxKey)),
        rectMoreOrLessEquals(topLeft & _boxSize),
      );
    },
  );

  testWidgets(
    'a sampling region grows only what its child paints, not the box that places it',
    (WidgetTester tester) async {
      const double ratio = 2;
      const Key leftPanel = ValueKey<String>('left-panel');
      const Key movedPanel = ValueKey<String>('moved-panel');
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = const Size(800 * ratio, 600 * ratio);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: <Widget>[
              Positioned(
                left: 0,
                right: 0,
                top: 100,
                height: 120,
                child: GlassSamplingRegion(
                  child: Stack(
                    children: <Widget>[
                      const Positioned(
                        left: 0,
                        right: 0,
                        top: 104,
                        height: 8,
                        child: SizedBox(),
                      ),
                      const Positioned(
                        left: 40,
                        top: 10,
                        width: 48,
                        height: 48,
                        child: Center(
                          child: ColoredBox(
                            key: leftPanel,
                            color: Color(0xFF336699),
                            child: SizedBox.expand(),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 300,
                        top: 40,
                        child: Transform.translate(
                          offset: const Offset(10, 20),
                          child: const ColoredBox(
                            key: movedPanel,
                            color: Color(0xFF993366),
                            child: SizedBox(width: 60, height: 30),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      final RenderGlassSamplingRegion region = tester
          .renderObject<RenderGlassSamplingRegion>(
            find.byType(GlassSamplingRegion),
          );
      final Rect painted = tester
          .getRect(find.byKey(leftPanel))
          .expandToInclude(tester.getRect(find.byKey(movedPanel)));
      expect(painted, const Rect.fromLTRB(40, 110, 370, 190));
      expect(
        region.lastPaintedRegion,
        glassSamplingBounds(painted, devicePixelRatio: ratio),
      );
    },
  );
}
