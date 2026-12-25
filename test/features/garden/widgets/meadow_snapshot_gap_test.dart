import 'package:field_notes/features/garden/scene/meadow_pacer.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/image_count.dart';
import '../support/meadow_stage_harness.dart';

const int _snapshotsPerGap = 4;

ImageCount _countImages() {
  final ImageCount count = ImageCount()..start();
  addTearDown(count.stop);
  return count;
}

Future<List<int>> _growOnFrames(
  WidgetTester tester,
  MeadowStageState state,
  ImageCount count,
) async {
  final List<int> perPump = <int>[];
  for (int i = 0; i < meadowBuildFrames && !state.debugIsReady; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    final int before = count.created;
    tester.binding.scheduleFrame();
    await tester.pump(const Duration(milliseconds: 1));
    perPump.add(count.created - before);
  }
  expect(state.debugIsReady, isTrue, reason: 'the meadow never finished');
  return perPump;
}

void main() {
  testWidgets(
    'a build on frames renders four images a frame even when the GPU estimate '
    'allows one step',
    (WidgetTester tester) async {
      useStageGpu(stepMs: 12);
      final ImageCount count = _countImages();
      final MeadowStageState state = await pumpMeadowStage(
        tester,
        sky: meadowNoon,
        tickers: false,
      );
      final List<int> perPump = await _growOnFrames(tester, state, count);
      expect(
        perPump,
        everyElement(lessThanOrEqualTo(_snapshotsPerGap)),
        reason: '$perPump',
      );
      expect(perPump, contains(_snapshotsPerGap), reason: '$perPump');
    },
  );

  testWidgets(
    'a build batch on frames stops at half the frame interval of processor '
    'time',
    (WidgetTester tester) async {
      final StageGpu gpu = useStageGpu(stepMs: 12);
      final MeadowStageState state = await pumpMeadowStage(
        tester,
        year: meadowLeapYear(),
      );
      gpu.busyStage = state;
      int threes = 0;
      for (int i = 0; i < meadowBuildFrames && !state.debugIsReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2)),
        );
        final int steps = state.debugBuildSteps;
        tester.binding.scheduleFrame();
        await tester.pump(const Duration(milliseconds: 1));
        final int stepped = state.debugBuildSteps - steps;
        expect(stepped, lessThanOrEqualTo(3), reason: 'pump $i');
        if (stepped == 3) {
          threes++;
        }
      }
      expect(state.debugIsReady, isTrue);
      expect(threes, greaterThan(0));
    },
  );

  testWidgets(
    'a sharpen build under a shown scene renders at most four images a frame',
    (WidgetTester tester) async {
      useStageGpu(stepMs: 0.1);
      const Key key = ValueKey<String>('sharpen stage');
      MeadowStageState state = await pumpMeadowStage(
        tester,
        year: meadowLeapYear(),
        tickers: false,
        stageKey: key,
      );
      await growMeadow(tester, state);
      const double ratio = 2;
      state = await pumpMeadowStage(
        tester,
        year: meadowLeapYear(),
        ratio: ratio,
        tickers: false,
        stageKey: key,
      );
      final double screen =
          MeadowViewport.resolve(
            box: meadowSidebarCard,
            cover: false,
            focusX: 0,
          ).scale *
          ratio;
      expect(state.debugSceneDensity, lessThan(screen));

      bool sharp() => (state.debugSceneDensity! - screen).abs() < 1e-9;
      final ImageCount count = _countImages();
      final List<int> perPump = <int>[];
      for (int i = 0; i < meadowBuildFrames && !sharp(); i++) {
        final int before = count.created;
        await tester.pump(const Duration(milliseconds: 16));
        perPump.add(count.created - before);
      }
      expect(sharp(), isTrue, reason: 'the meadow never sharpened');
      expect(
        perPump,
        everyElement(lessThanOrEqualTo(_snapshotsPerGap)),
        reason: '$perPump',
      );
      expect(perPump, contains(_snapshotsPerGap), reason: '$perPump');
    },
  );

  testWidgets(
    'work on frames sends no marker and fills the room whatever the learned '
    'estimate',
    (WidgetTester tester) async {
      final StageGpu quick = useStageGpu(stepMs: 0.1);
      final ImageCount count = _countImages();
      MeadowStageState state = await pumpMeadowStage(
        tester,
        sky: meadowNoon,
        tickers: false,
      );
      await _growOnFrames(tester, state, count);
      expect(quick.markers, 0, reason: 'no marker for work on frames');
      expect(quick.sent, isNotEmpty);
      for (final StageBatch batch in quick.sent) {
        expect(batch.phase, isNot(SchedulerPhase.idle), reason: '$batch');
      }
      for (final MeadowWork kind in MeadowWork.values) {
        expect(quick.estimateOf(kind), isNull, reason: '$kind');
      }
      await tester.pumpWidget(const SizedBox());

      final StageGpu slow = useStageGpu(stepMs: 12);
      const Key key = ValueKey<String>('framed work stage');
      state = await pumpMeadowStage(
        tester,
        year: meadowLeapYear(),
        tickers: false,
        stageKey: key,
      );
      await growMeadow(tester, state);
      expect(
        slow.estimateOf(MeadowWork.layers),
        const Duration(microseconds: 12000),
      );
      expect(
        slow.allowance(
          MeadowWork.layers,
          share: const Duration(microseconds: 16667),
        ),
        1,
      );
      const double ratio = 2;
      state = await pumpMeadowStage(
        tester,
        year: meadowLeapYear(),
        ratio: ratio,
        tickers: false,
        stageKey: key,
      );
      final double screen =
          MeadowViewport.resolve(
            box: meadowSidebarCard,
            cover: false,
            focusX: 0,
          ).scale *
          ratio;
      bool sharp() => (state.debugSceneDensity! - screen).abs() < 1e-9;
      final int markers = slow.markers;
      final int shown = slow.sent.length;
      final List<int> perPump = <int>[];
      for (int i = 0; i < meadowBuildFrames && !sharp(); i++) {
        final int before = count.created;
        await tester.pump(const Duration(milliseconds: 16));
        perPump.add(count.created - before);
      }
      expect(sharp(), isTrue, reason: 'the meadow never sharpened');
      expect(slow.markers, markers, reason: 'no marker during the sharpen');
      final List<StageBatch> sharpening = slow.sent.sublist(shown);
      expect(sharpening, isNotEmpty);
      for (final StageBatch batch in sharpening) {
        expect(batch.phase, isNot(SchedulerPhase.idle), reason: '$batch');
      }
      expect(
        perPump,
        everyElement(lessThanOrEqualTo(_snapshotsPerGap)),
        reason: '$perPump',
      );
      expect(perPump, contains(_snapshotsPerGap), reason: '$perPump');
    },
  );
}
