import 'dart:ui' as ui;

import 'package:field_notes/design/flowers/petal_art.dart';
import 'package:field_notes/design/flowers/petal_sprite.dart';
import 'package:field_notes/design/motion/motion.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _view = Size(1280, 800);
const Duration _drifting = Duration(seconds: 2);
const int _widePetals = 6;

Future<List<Invocation>> _driftAt(
  WidgetTester tester,
  double pixelRatio,
) async {
  tester.view.physicalSize = _view * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: _view, devicePixelRatio: pixelRatio),
      child: const Directionality(
        textDirection: TextDirection.ltr,
        child: PetalDrift(flower: FlowerKind.peony),
      ),
    ),
  );
  await tester.pump(_drifting);
  final RenderCustomPaint render = tester.renderObject<RenderCustomPaint>(
    find.descendant(
      of: find.byType(PetalDrift),
      matching: find.byType(CustomPaint),
    ),
  );
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  render.painter!.paint(canvas, render.size);
  return <Invocation>[
    for (final RecordedInvocation call in canvas.invocations) call.invocation,
  ];
}

List<Invocation> _named(List<Invocation> calls, Symbol name) => <Invocation>[
  for (final Invocation call in calls)
    if (call.memberName == name) call,
];

ui.Image _spriteFor(int index, double pixelRatio) {
  final PetalArt art = petalArtFor(FlowerKind.peony)!;
  return petalSprite(
    art,
    size: art.sizeOn(PetalScreen.wide),
    pixelRatio: pixelRatio,
    alternate: index.isOdd,
  );
}

void _expectSprites(List<Invocation> draws, double pixelRatio) {
  for (final (int index, Invocation draw) in draws.indexed) {
    expect(
      identical(draw.positionalArguments[0], _spriteFor(index, pixelRatio)),
      isTrue,
      reason: 'petal $index at pixel ratio $pixelRatio',
    );
  }
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

void main() {
  testWidgets(
    'floating petals draw cached sprites with medium filtering and no paths',
    (WidgetTester tester) async {
      final List<Invocation> calls = await _driftAt(tester, 2);
      final List<Invocation> draws = _named(calls, #drawImageRect);

      expect(draws, hasLength(_widePetals));
      expect(_named(calls, #drawPath), isEmpty);
      _expectSprites(draws, 2);
      for (final (int index, Invocation draw) in draws.indexed) {
        expect(
          (draw.positionalArguments[3] as Paint).filterQuality,
          FilterQuality.medium,
          reason: 'petal $index',
        );
      }
      await _unmount(tester);
    },
  );

  testWidgets('floating petals follow the screen pixel ratio', (
    WidgetTester tester,
  ) async {
    final List<Invocation> draws = _named(
      await _driftAt(tester, 3),
      #drawImageRect,
    );

    expect(draws, hasLength(_widePetals));
    _expectSprites(draws, 3);
    await _unmount(tester);
  });
}
