import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/model/garden_motion.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/meadow_stage_harness.dart';

const double _latitude = 53.55;
const int _settledSummerDay = 197;
const int _earlyInTheTurnIntoSummer = 144;
const SeasonMoment _summer = SeasonMoment.settled(Season.summer);
const SeasonMoment _winter = SeasonMoment.settled(Season.winter);

late MeadowYear _year;

Future<MeadowStageState> _pump(
  WidgetTester tester, {
  required SeasonPick pick,
  int growthPoint = _settledSummerDay,
  bool reduceMotion = false,
  SkyScene? sky,
}) async {
  const Size box = meadowSidebarCard;
  tester.view.physicalSize = Size(box.width + 40, box.height + 40);
  tester.view.devicePixelRatio = 1;
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: fieldNotesTheme(platform: TargetPlatform.macOS),
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: Scaffold(
            body: Center(
              child: SizedBox.fromSize(
                size: box,
                child: MeadowStage(
                  year: _year,
                  seed: meadowSeed(meadowStageKey, _year.year),
                  sky: sky ?? meadowNoon,
                  morning: false,
                  mode: MeadowSceneMode.page,
                  compact: false,
                  growthPoint: growthPoint,
                  motion: GardenMotionProfile.reduced,
                  seasonPick: pick,
                  latitude: _latitude,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.state<MeadowStageState>(find.byType(MeadowStage));
}

Future<MeadowStageState> _turningToWinter(WidgetTester tester) async {
  final MeadowStageState stage = await _pump(tester, pick: SeasonPick.summer);
  await growMeadow(tester, stage);
  await tester.pump();
  expect(stage.season, _summer);
  await _pump(tester, pick: SeasonPick.winter);
  await tester.pump(const Duration(milliseconds: 100));
  return stage;
}

void _expectTurningToWinter(SeasonMoment moment, double near) {
  expect(moment.season, Season.summer, reason: '$moment');
  expect(moment.next, Season.winter, reason: '$moment');
  expect(moment.turn, closeTo(near, 0.03), reason: '$moment');
}

void main() {
  setUpAll(() {
    _year = meadowLeapYear();
  });

  testWidgets('a rebuild that repeats the picked season keeps the turn at '
      'its eight-second pace', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    final MeadowStageState stage = await _turningToWinter(tester);
    await _pump(tester, pick: SeasonPick.winter);
    await tester.pump(const Duration(seconds: 2));
    _expectTurningToWinter(stage.season, 2.1 / 8);
    await _pump(tester, pick: SeasonPick.winter);
    await tester.pump(const Duration(seconds: 2));
    _expectTurningToWinter(stage.season, 4.1 / 8);
    await tester.pump(const Duration(seconds: 4));
    expect(stage.season, _winter);
  });

  testWidgets('switching reduced motion on during a turn settles the meadow '
      'on the turn\'s season at once', (WidgetTester tester) async {
    addTearDown(tester.view.reset);
    final MeadowStageState stage = await _turningToWinter(tester);
    await tester.pump(const Duration(seconds: 1));
    _expectTurningToWinter(stage.season, 1.1 / 8);
    await _pump(tester, pick: SeasonPick.winter, reduceMotion: true);
    await tester.pump();
    expect(stage.season, _winter);
    expect(stage.debugFrame!.season, _winter);
  });

  testWidgets('fireflies follow the season\'s share of them through a turn', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.reset);
    final MeadowStageState summer = await _pump(
      tester,
      pick: SeasonPick.followsYear,
      sky: meadowMidnight,
    );
    await growMeadow(tester, summer);
    await tester.pump();
    expect(summer.debugFrame!.season, _summer);
    final int all = summer.debugFrame!.fireflies.length;
    expect(all, greaterThan(0));
    await tester.pumpWidget(const SizedBox());

    final MeadowStageState early = await _pump(
      tester,
      pick: SeasonPick.followsYear,
      growthPoint: _earlyInTheTurnIntoSummer,
      sky: meadowMidnight,
    );
    await growMeadow(tester, early);
    await tester.pump();
    final SeasonMoment moment = early.debugFrame!.season;
    expect(moment.next, Season.summer, reason: '$moment');
    expect(moment.isSettled, isFalse, reason: '$moment');
    final double share = seasonLife(moment, night: true).fireflies;
    expect(share, inExclusiveRange(0, 0.5), reason: '$moment');
    expect(
      early.debugFrame!.fireflies,
      hasLength(meadowCreatureShare(List<int>.filled(all, 0), share).length),
      reason: '$moment shares $share of $all fireflies',
    );
  });
}
