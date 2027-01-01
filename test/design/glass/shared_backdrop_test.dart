import 'package:field_notes/design/glass/glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Stripes extends CustomPainter {
  const _Stripes(this.phase) : super(repaint: phase);

  final ValueNotifier<int> phase;

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < 12; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * size.width / 12, 0, size.width / 12, size.height),
        Paint()
          ..color = Color.fromARGB(
            255,
            (i * 20 + phase.value * 7) % 256,
            (i * 40) % 256,
            200,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}

Widget _panels({required ValueNotifier<int> phase, required bool shared}) {
  final Widget picture = CustomPaint(
    painter: _Stripes(phase),
    child: const SizedBox.expand(),
  );
  final Widget stack = Stack(
    children: <Widget>[
      Positioned.fill(
        child: shared ? SharedBackdropSource(child: picture) : picture,
      ),
      for (int i = 0; i < 6; i++)
        Positioned(
          left: 20 + (i % 3) * 250,
          top: 40 + (i ~/ 3) * 250,
          width: 200,
          height: 150,
          child: const GlassSurface(
            tone: GlassTone.scene,
            borderRadius: BorderRadius.all(Radius.circular(16)),
            child: SizedBox.expand(),
          ),
        ),
    ],
  );
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: shared ? SharedBackdrop(child: stack) : stack,
  );
}

int _backdropFilters(WidgetTester tester) {
  int count = 0;
  void visit(Layer layer) {
    if (layer is BackdropFilterLayer) {
      count++;
    }
    if (layer is ContainerLayer) {
      Layer? child = layer.firstChild;
      while (child != null) {
        visit(child);
        child = child.nextSibling;
      }
    }
  }

  for (final Layer layer in tester.layers) {
    if (layer.parent == null) {
      visit(layer);
    }
  }
  return count;
}

void main() {
  testWidgets('six panels share one copy a frame and add no backdrop filter', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ValueNotifier<int> phase = ValueNotifier<int>(0);
    addTearDown(phase.dispose);

    await tester.pumpWidget(_panels(phase: phase, shared: true));
    await tester.pump();
    await tester.pump();
    final SharedBackdropState scope = tester.state<SharedBackdropState>(
      find.byType(SharedBackdrop),
    );
    final int settled = scope.debugCopies;
    expect(settled, greaterThanOrEqualTo(1));

    for (int frame = 1; frame <= 3; frame++) {
      phase.value = frame;
      await tester.pump();
    }
    expect(scope.debugCopies, settled + 3);

    for (int frame = 0; frame < 3; frame++) {
      await tester.pump();
    }
    expect(scope.debugCopies, settled + 3);
    expect(_backdropFilters(tester), 0);

    await tester.pumpWidget(_panels(phase: phase, shared: false));
    await tester.pump();
    expect(_backdropFilters(tester), greaterThanOrEqualTo(1));
  });
}
