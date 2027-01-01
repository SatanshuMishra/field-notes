import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_picker_page.dart';
import 'package:field_notes/features/garden/widgets/next_year_widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../settings/support/fake_settings_repository.dart';
import 'support/garden_harness.dart';

const int _meadowKey = 24601;
const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 800);

Future<void> _pumpMeadow(
  WidgetTester tester, {
  required DateTime now,
  required FakeSettingsRepository settings,
  required TargetPlatform platform,
  Size? window,
}) async {
  final bool phone = platform == TargetPlatform.android;
  tester.view.physicalSize = window ?? (phone ? _phone : _desktop);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  debugDefaultTargetPlatformOverride = platform;
  final SkyLocation location = resolveSkyLocation(null, now.timeZoneOffset);
  final List<Day> days = <Day>[
    for (int day = 1; day < now.day; day++)
      dayOf(
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}',
        mood: Mood.happy,
      ),
  ];
  await tester.pumpWidget(
    gardenHarness(
      const GardenScreen(),
      platform: platform,
      overrides: <Override>[
        settingsRepositoryProvider.overrideWithValue(settings),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
        allDaysProvider.overrideWith(
          (Ref ref) => Stream<List<Day>>.value(days),
        ),
        journalEntryCountsProvider.overrideWith(
          (Ref ref) => Stream<Map<String, int>>.value(<String, int>{
            for (final Day day in days) day.date: 1,
          }),
        ),
        meadowKeyProvider.overrideWith(
          (Ref ref) => Future<int>.value(_meadowKey),
        ),
        skyClockProvider.overrideWithValue(() => now),
        skyLocationProvider.overrideWith((Ref ref) async => location),
      ],
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 8; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
  debugDefaultTargetPlatformOverride = null;
}

int _sceneSeed(WidgetTester tester) =>
    tester.widget<MeadowStage>(find.byType(MeadowStage)).seed;

void main() {
  testWidgets('a picked 2027 grows on its land and offers Replay 2026', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _pumpMeadow(
      tester,
      now: DateTime(2027, 1, 2, 10),
      settings: FakeSettingsRepository(yearLands: const <int, int>{2027: 4242}),
      platform: TargetPlatform.android,
    );
    expect(_sceneSeed(tester), 4242);
    expect(find.bySemanticsLabel('Replay 2026'), findsOneWidget);
    final Rect corner = tester.getRect(find.byKey(yearCornerKey));
    expect(corner.top, lessThan(_phone.height / 4));
    expect(corner.left, greaterThan(_phone.width / 2));
    await _close(tester);
    semantics.dispose();
  });

  testWidgets('Replay 2026 opens your 2026 meadow and is then gone', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final FakeSettingsRepository settings = FakeSettingsRepository(
      yearLands: const <int, int>{2027: 4242},
    );
    await _pumpMeadow(
      tester,
      now: DateTime(2027, 1, 2, 10),
      settings: settings,
      platform: TargetPlatform.android,
    );
    await tester.tap(find.bySemanticsLabel('Replay 2026'));
    await _settle(tester);
    expect(find.text('your 2026 meadow'), findsOneWidget);
    expect(await settings.meadowReplayedYears(), <int>{2026});

    await tester.tap(find.byKey(meadowThisYearButtonKey));
    await _settle(tester);
    expect(find.text('your meadow'), findsOneWidget);
    expect(find.bySemanticsLabel('Replay 2026'), findsNothing);
    await _close(tester);
    semantics.dispose();
  });

  testWidgets(
    'an unpicked January opens the picker and Keep lands on the meadow',
    (WidgetTester tester) async {
      final int land = meadowSeed(_meadowKey, 2027);
      final FakeSettingsRepository settings = FakeSettingsRepository();
      await _pumpMeadow(
        tester,
        now: DateTime(2027, 1, 5, 10),
        settings: settings,
        platform: TargetPlatform.android,
      );
      expect(
        tester.widget<MeadowPickerPage>(find.byType(MeadowPickerPage)).year,
        2027,
      );

      await tester.tap(find.byKey(meadowPickerKeepKey));
      await _settle(tester);
      expect(find.byType(MeadowPickerPage), findsNothing);
      expect(_sceneSeed(tester), land);
      expect(find.byType(MeadowPickerPage), findsNothing);
      expect(find.text('Kept for 2027'), findsOneWidget);
      expect(await settings.yearLands(), <int, int>{2027: land});
      dismissTransientToast();
      await _close(tester);
    },
  );
}
