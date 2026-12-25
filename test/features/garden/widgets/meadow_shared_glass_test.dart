import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/database/app_database.dart' as db;
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/garden/garden.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/onboarding/chapters/sample_year.dart';
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../capture/core/capture_test_support.dart' show newTestDatabase;
import '../../settings/support/fake_settings_repository.dart';
import '../support/garden_harness.dart';

const int _readyFrames = 6000;

final DateTime _noon = DateTime.utc(2026, 9, 28, 18);
final SkyLocation _edmonton = resolveSkyLocation(
  'America/Edmonton',
  const Duration(hours: -6),
);
final SkyLocation _solarClock = resolveSkyLocation(
  null,
  DateTime(2023, 9, 23).timeZoneOffset,
);

Future<void> _pumpGarden(
  WidgetTester tester, {
  required Size window,
  required TargetPlatform platform,
}) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FakeSettingsRepository settings = FakeSettingsRepository();
  await tester.pumpWidget(
    gardenHarness(
      const GardenScreen(),
      platform: platform,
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
          (Ref ref) => Stream<Map<String, int>>.value(const <String, int>{}),
        ),
        meadowKeyProvider.overrideWith((Ref ref) => Future<int>.value(7)),
        skyClockProvider.overrideWithValue(() => _noon),
        skyLocationProvider.overrideWith((Ref ref) async => _edmonton),
      ],
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<db.AppDatabase> _pumpYearScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db.AppDatabase database = newTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        for (final Override override in shellOverrides())
          if (override.origin != journalRepositoryProvider) override,
        journalRepositoryProvider.overrideWithValue(
          DriftJournalRepository(database, recorder: ChangeRecorder(database)),
        ),
        skyLocationProvider.overrideWith((Ref ref) async => _solarClock),
        onboardingControllerProvider.overrideWithBuild(
          (Ref ref, OnboardingController controller) => OnboardingFlowRunning(
            chapter: OnboardingChapter.year,
            draft: OnboardingDraft(
              entryDate: '2026-10-01',
              regionWeek: WeekStart.sunday,
              week: WeekStart.sunday,
              yearPicking: false,
              yearLand: sampleMeadowSeed,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: fieldNotesTheme(platform: defaultTargetPlatform),
        home: const Material(child: YearChapter(layout: ShellLayout.bottomBar)),
      ),
    ),
  );
  return database;
}

Future<void> _untilReady(WidgetTester tester) async {
  final MeadowStageState stage = tester.state<MeadowStageState>(
    find.byType(MeadowStage),
  );
  for (int i = 0; i < _readyFrames && !stage.debugIsReady; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(stage.debugIsReady, isTrue, reason: 'the meadow never finished');
  await tester.pump(const Duration(milliseconds: 16));
  await tester.pump(const Duration(milliseconds: 16));
}

void _expectSharedGlass(WidgetTester tester, String screen) {
  expect(find.byType(SharedBackdrop), findsOneWidget, reason: screen);
  expect(find.byType(GlassSurface), findsAtLeastNWidgets(1), reason: screen);
  expect(
    tester.layers.whereType<BackdropFilterLayer>(),
    isEmpty,
    reason: screen,
  );
}

void main() {
  testWidgets('the meadow screens draw their glass with no backdrop filter', (
    WidgetTester tester,
  ) async {
    await _pumpGarden(
      tester,
      window: const Size(1280, 800),
      platform: TargetPlatform.macOS,
    );
    await _untilReady(tester);
    _expectSharedGlass(tester, 'desktop page');

    await tester.tap(find.byKey(meadowFullScreenButtonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _untilReady(tester);
    _expectSharedGlass(tester, 'full screen');

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpGarden(
      tester,
      window: const Size(390, 844),
      platform: TargetPlatform.android,
    );
    await _untilReady(tester);
    _expectSharedGlass(tester, 'phone page');

    await tester.pumpWidget(const SizedBox.shrink());
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final db.AppDatabase database = await _pumpYearScreen(tester);
      await _untilReady(tester);
      _expectSharedGlass(tester, 'year screen');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 1));
      await database.close();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
