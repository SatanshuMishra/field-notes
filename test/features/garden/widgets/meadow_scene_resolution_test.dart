import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/model/garden_motion.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';

const int _meadowKey = 20280229;
const int _buildFrames = 6000;
const Size _macWindow = Size(1148, 772);
const Size _phoneScreen = Size(411.4, 868.6);

final SkyScene _noon = skySceneAt(
  DateTime.utc(2028, 6, 21, 19, 30),
  53.55,
  -113.4667,
);

MeadowYear _leapYear() => MeadowYear.build(
  days: <Day>[
    for (int i = 0; i < 366; i++)
      dayOf(
        captureDateKey(DateTime(2028, 1, 1 + i)),
        mood: moodOrder[(i ~/ 5) % moodOrder.length],
      ),
  ],
  entryCounts: <String, int>{
    for (int i = 0; i < 366; i++)
      captureDateKey(DateTime(2028, 1, 1 + i)): 1 + i % 4,
  },
  year: 2028,
  today: DateTime(2029, 3, 1),
);

Future<MeadowStageState> _pumpStage(
  WidgetTester tester, {
  required Size box,
  required double ratio,
  required bool compact,
  required MeadowSceneMode mode,
}) async {
  final MeadowYear year = _leapYear();
  tester.view.physicalSize = box * ratio;
  tester.view.devicePixelRatio = ratio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: fieldNotesTheme(
        platform: compact ? TargetPlatform.android : TargetPlatform.macOS,
      ),
      home: MeadowStage(
        year: year,
        seed: meadowSeed(_meadowKey, year.year),
        sky: _noon,
        morning: false,
        mode: mode,
        compact: compact,
        motion: GardenMotionProfile.reduced,
        cover: true,
      ),
    ),
  );
  return tester.state<MeadowStageState>(find.byType(MeadowStage));
}

Future<void> _ready(WidgetTester tester, MeadowStageState state) async {
  for (int i = 0; i < _buildFrames && !state.debugIsReady; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(state.debugIsReady, isTrue, reason: 'the meadow never finished');
}

void main() {
  for (final (
        String name,
        Size box,
        double ratio,
        bool compact,
        MeadowSceneMode mode,
      )
      in <(String, Size, double, bool, MeadowSceneMode)>[
        ('a Mac window', _macWindow, 1, false, MeadowSceneMode.page),
        ('a phone page', _phoneScreen, 1, true, MeadowSceneMode.page),
        (
          'a phone in full screen',
          _phoneScreen,
          1.25,
          true,
          MeadowSceneMode.full,
        ),
      ]) {
    testWidgets(
      'the landscape and the flowers are baked at the screen resolution on '
      '$name',
      (WidgetTester tester) async {
        final MeadowStageState state = await _pumpStage(
          tester,
          box: box,
          ratio: ratio,
          compact: compact,
          mode: mode,
        );
        final double screen =
            MeadowViewport.resolve(box: box, cover: true, focusX: 0).scale *
            ratio;
        await _ready(tester, state);
        expect(state.debugSceneDensity, closeTo(screen, 1e-9));
        expect(state.debugEngine!.density, closeTo(screen, 1e-9));
      },
    );
  }
}
