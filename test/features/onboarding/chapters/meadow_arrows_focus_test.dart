import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../settings/support/fake_settings_repository.dart';

const Size _desktop = Size(1200, 760);

final DateTime _noon = DateTime(2026, 6, 10, 12);
final SkyLocation _location = resolveSkyLocation(null, Duration.zero);
final int _land = meadowSeed(24601, 2026);

List<Override> _overrides(FakeSettingsRepository settings) => <Override>[
  for (final Override override in shellOverrides())
    if (override.origin != settingsRepositoryProvider) override,
  settingsRepositoryProvider.overrideWithValue(settings),
  skyClockProvider.overrideWithValue(() => _noon),
  skyLocationProvider.overrideWith((Ref ref) async => _location),
  journalSettingChangesProvider.overrideWith(
    (Ref ref) => Stream<Map<String, String>>.value(const <String, String>{}),
  ),
  onboardingCountryCodeProvider.overrideWithValue('US'),
  onboardingControllerProvider.overrideWithBuild(
    (Ref ref, OnboardingController controller) => const OnboardingFlowRunning(
      chapter: OnboardingChapter.year,
      draft: OnboardingDraft(
        entryDate: '2026-06-10',
        regionWeek: WeekStart.sunday,
        week: WeekStart.sunday,
      ),
    ),
  ),
];

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

int _seed(WidgetTester tester) =>
    tester.widget<MeadowStage>(find.byType(MeadowStage)).seed;

FocusNode _nodeOf(WidgetTester tester, Key key) => Focus.of(
  tester.element(
    find.descendant(
      of: find.byKey(key),
      matching: find.byKey(pressableHoverFillKey),
    ),
  ),
);

Future<void> _enter(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await _settle(tester);
}

Future<FakeSettingsRepository> _pumpDesktop(WidgetTester tester) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final FakeSettingsRepository settings = FakeSettingsRepository();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(settings),
      child: MaterialApp(
        theme: fieldNotesTheme(platform: TargetPlatform.windows),
        home: const Material(
          child: OnboardingFrame(layout: ShellLayout.sidebar),
        ),
      ),
    ),
  );
  await _settle(tester);
  return settings;
}

Future<void> _onDesktop(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('enter on next at the end of the meadows moves focus to previous '
      'and never keeps the meadow', (WidgetTester tester) async {
    await _onDesktop(() async {
      final FakeSettingsRepository settings = await _pumpDesktop(tester);
      await tester.tap(find.byKey(meadowShuffleKey));
      await _settle(tester);
      final int shuffled = _seed(tester);
      await tester.tap(find.byKey(meadowPreviousKey));
      await _settle(tester);
      expect(_seed(tester), _land);

      _nodeOf(tester, meadowNextKey).requestFocus();
      await tester.pump();
      await _enter(tester);
      expect(_seed(tester), shuffled);
      expect(
        FocusManager.instance.primaryFocus,
        _nodeOf(tester, meadowPreviousKey),
      );

      await _enter(tester);
      expect(_seed(tester), _land);
      expect(await settings.yearLands(), isEmpty);
      expect(find.byKey(meadowPickingControlsKey), findsOneWidget);
      await _close(tester);
    });
  });

  testWidgets('enter on previous at the start of the meadows moves focus to '
      'next and never keeps the meadow', (WidgetTester tester) async {
    await _onDesktop(() async {
      final FakeSettingsRepository settings = await _pumpDesktop(tester);
      await tester.tap(find.byKey(meadowShuffleKey));
      await _settle(tester);
      final int shuffled = _seed(tester);

      _nodeOf(tester, meadowPreviousKey).requestFocus();
      await tester.pump();
      await _enter(tester);
      expect(_seed(tester), _land);
      expect(
        FocusManager.instance.primaryFocus,
        _nodeOf(tester, meadowNextKey),
      );

      await _enter(tester);
      expect(_seed(tester), shuffled);
      expect(await settings.yearLands(), isEmpty);
      expect(find.byKey(meadowPickingControlsKey), findsOneWidget);
      await _close(tester);
    });
  });
}
