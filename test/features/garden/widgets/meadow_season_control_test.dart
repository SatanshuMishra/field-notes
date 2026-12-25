import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_desktop_page.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../settings/support/fake_settings_repository.dart';
import '../support/garden_harness.dart';

const Size _desktop = Size(1280, 800);

final DateTime _noon = DateTime.utc(2026, 9, 28, 18);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  const Duration(hours: -6),
);

void main() {
  testWidgets(
    'the season control offers follows the year and the four seasons and saves the pick',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      tester.view.physicalSize = _desktop;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final FakeSettingsRepository settings = FakeSettingsRepository();
      await tester.pumpWidget(
        gardenHarness(
          const GardenScreen(),
          platform: TargetPlatform.macOS,
          settings: settings.watch(),
          overrides: <Override>[
            settingsRepositoryProvider.overrideWithValue(settings),
            journalSettingChangesProvider.overrideWith(
              (Ref ref) =>
                  Stream<Map<String, String>>.value(const <String, String>{}),
            ),
            allDaysProvider.overrideWith(
              (Ref ref) => Stream<List<Day>>.value(<Day>[
                dayOf('2026-09-28', mood: Mood.calm),
              ]),
            ),
            journalEntryCountsProvider.overrideWith(
              (Ref ref) =>
                  Stream<Map<String, int>>.value(const <String, int>{}),
            ),
            meadowKeyProvider.overrideWith((Ref ref) => Future<int>.value(7)),
            skyClockProvider.overrideWithValue(() => _noon),
            skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();

      final Finder followsTheYear = find.bySemanticsLabel(
        'Season, Follows the year',
      );
      expect(followsTheYear, findsOneWidget);

      await tester.tap(followsTheYear);
      await tester.pump();
      final Finder dropUp = find.byKey(meadowDropUpKey);
      expect(dropUp, findsOneWidget);
      final List<String> choices = <String>[
        for (final MeadowTimeRow row in tester.widgetList<MeadowTimeRow>(
          find.descendant(of: dropUp, matching: find.byType(MeadowTimeRow)),
        ))
          row.label,
      ];
      expect(choices, <String>[
        'Follows the year',
        'Spring',
        'Summer',
        'Autumn',
        'Winter',
      ]);

      await tester.tap(
        find.descendant(of: dropUp, matching: find.text('Winter')),
      );
      await tester.pump();
      await tester.pump();

      expect(settings.meadowSeasonPickWrites, <SeasonPick>[SeasonPick.winter]);
      expect(find.byKey(meadowDropUpKey), findsNothing);
      expect(find.bySemanticsLabel('Season, Winter'), findsOneWidget);
      expect(find.bySemanticsLabel('Season, Follows the year'), findsNothing);
      semantics.dispose();
    },
  );
}
