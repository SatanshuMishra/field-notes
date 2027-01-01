import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/model/garden_motion.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';

const int _meadowKey = 20280229;
const int _buildFrames = 6000;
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

MeadowStage _stage(MeadowYear year, MeadowSceneMode mode, Key key) =>
    MeadowStage(
      key: key,
      year: year,
      seed: meadowSeed(_meadowKey, year.year),
      sky: _noon,
      morning: false,
      mode: mode,
      compact: true,
      motion: GardenMotionProfile.reduced,
      cover: true,
    );

const Key _pageKey = ValueKey<String>('page');
const Key _fullKey = ValueKey<String>('full');

void main() {
  testWidgets(
    'the full-screen Meadow over the page shares the page scene images and '
    'the page keeps them when full screen closes',
    (WidgetTester tester) async {
      final MeadowYear year = _leapYear();
      tester.view.physicalSize = _phoneScreen;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final GlobalKey<NavigatorState> navigator = GlobalKey<NavigatorState>();
      final double screen = MeadowViewport.resolve(
        box: _phoneScreen,
        cover: true,
        focusX: 0,
      ).scale;
      MeadowEngine? sharp(Key key) {
        final MeadowStageState state = tester.state<MeadowStageState>(
          find.byKey(key, skipOffstage: false),
        );
        final double? density = state.debugSceneDensity;
        if (!state.debugIsReady ||
            density == null ||
            (density - screen).abs() >= 1e-9) {
          return null;
        }
        return state.debugEngine;
      }

      Future<MeadowEngine?> settle(Key key) async {
        for (int i = 0; i < _buildFrames && sharp(key) == null; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 2)),
          );
          await tester.pump(const Duration(milliseconds: 16));
        }
        return sharp(key);
      }

      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          debugShowCheckedModeBanner: false,
          theme: fieldNotesTheme(platform: TargetPlatform.android),
          home: _stage(year, MeadowSceneMode.page, _pageKey),
        ),
      );
      final MeadowEngine? page = await settle(_pageKey);
      expect(page, isNotNull);

      navigator.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondary,
          ) => _stage(year, MeadowSceneMode.full, _fullKey),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final MeadowEngine? full = await settle(_fullKey);
      expect(full, same(page));

      navigator.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final MeadowStageState kept = tester.state<MeadowStageState>(
        find.byKey(_pageKey, skipOffstage: false),
      );
      expect(kept.debugEngine, same(page));
      expect(page!.ready, isTrue);
    },
  );
}
