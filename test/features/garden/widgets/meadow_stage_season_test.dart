import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/model/garden_motion.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/meadow_stage_harness.dart';

const double _edmonton = 53.55;
const double _capeTown = -33.9;

Future<MeadowStageState> _pumpSeasonStage(
  WidgetTester tester, {
  required int growthPoint,
  required SeasonPick seasonPick,
  required double latitude,
}) async {
  final MeadowYear year = meadowLeapYear();
  const Size box = meadowSidebarCard;
  tester.view.physicalSize = Size(
    box.width + 2 * meadowStageMargin,
    box.height + 2 * meadowStageMargin,
  );
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: fieldNotesTheme(platform: TargetPlatform.macOS),
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: SizedBox.fromSize(
                size: box,
                child: MeadowStage(
                  key: UniqueKey(),
                  year: year,
                  seed: meadowSeed(meadowStageKey, year.year),
                  sky: meadowNoon,
                  morning: false,
                  mode: MeadowSceneMode.page,
                  compact: false,
                  growthPoint: growthPoint,
                  motion: GardenMotionProfile.reduced,
                  seasonPick: seasonPick,
                  latitude: latitude,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  final MeadowStageState state = tester.state<MeadowStageState>(
    find.byType(MeadowStage),
  );
  await growMeadow(tester, state);
  await tester.pump();
  return state;
}

void main() {
  testWidgets(
    'the stage shows the season of its growth day and a picked season instead',
    (WidgetTester tester) async {
      Future<SeasonMoment> shownFor(
        int growthPoint,
        SeasonPick seasonPick,
        double latitude,
      ) async {
        final MeadowStageState state = await _pumpSeasonStage(
          tester,
          growthPoint: growthPoint,
          seasonPick: seasonPick,
          latitude: latitude,
        );
        final SeasonMoment? season = state.debugFrame?.season;
        expect(season, isNotNull);
        return season!;
      }

      expect(
        await shownFor(197, SeasonPick.followsYear, _edmonton),
        const SeasonMoment.settled(Season.summer),
      );
      expect(
        await shownFor(15, SeasonPick.followsYear, _edmonton),
        const SeasonMoment.settled(Season.winter),
      );
      expect(
        await shownFor(197, SeasonPick.followsYear, _capeTown),
        const SeasonMoment.settled(Season.winter),
      );
      final SeasonMoment turning = await shownFor(
        245,
        SeasonPick.followsYear,
        _edmonton,
      );
      expect(turning.season, Season.summer);
      expect(turning.next, Season.autumn);
      expect(turning.turn, inInclusiveRange(0.4, 0.6));
      expect(
        await shownFor(197, SeasonPick.autumn, _edmonton),
        const SeasonMoment.settled(Season.autumn),
      );
    },
  );
}
