import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/meadow_stage_harness.dart';

const Key _stage = ValueKey<String>('meadow stage engine');
const int _settleFrames = 64;

void main() {
  testWidgets('the stage draws through one engine and a new sky reuses it', (
    WidgetTester tester,
  ) async {
    final MeadowStageState state = await pumpMeadowStage(
      tester,
      year: meadowLeapYear(),
      box: meadowSidebarCard,
      stageKey: _stage,
    );
    await growMeadow(tester, state);
    await tester.pump();

    final MeadowEngine? engine = state.debugEngine;
    final MeadowFrame? first = state.debugFrame;
    expect(engine, isA<MeadowEngine>());
    expect(first, isA<MeadowFrame>());
    expect(first!.viewport, state.debugViewport);
    expect(state.debugImageBytes, engine!.heldBytes);
    final int imagesMade = engine.imagesMade;
    final MeadowPalette firstPalette = first.palette;

    final MeadowStageState again = await pumpMeadowStage(
      tester,
      year: meadowLeapYear(),
      box: meadowSidebarCard,
      stageKey: _stage,
      sky: meadowMidnight,
    );
    for (int i = 0; i < _settleFrames && again.debugIsRecolouring; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();

    expect(again, same(state));
    expect(again.debugEngine, same(engine));
    expect(engine.imagesMade, imagesMade);
    expect(again.debugFrame!.palette, isNot(firstPalette));
  });
}
