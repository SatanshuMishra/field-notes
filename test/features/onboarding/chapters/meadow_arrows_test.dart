import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../settings/support/fake_settings_repository.dart';

const Size _phone = Size(384, 832);
const int _meadowKey = 24601;

final DateTime _noon = DateTime(2026, 6, 10, 12);
final SkyLocation _location = resolveSkyLocation(null, Duration.zero);
final int _land = meadowSeed(_meadowKey, 2026);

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

Future<void> _pumpYear(WidgetTester tester) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(FakeSettingsRepository()),
      child: MaterialApp(
        theme: fieldNotesTheme(platform: TargetPlatform.android),
        home: const Material(
          child: OnboardingFrame(layout: ShellLayout.bottomBar),
        ),
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _close(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

int _sceneSeed(WidgetTester tester) =>
    tester.widget<MeadowStage>(find.byType(MeadowStage)).seed;

Future<int> _press(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await _settle(tester);
  return _sceneSeed(tester);
}

void _expectArrows(
  WidgetTester tester, {
  required bool previous,
  required bool next,
}) {
  expect(
    tester.getSemantics(find.byKey(meadowPreviousKey)),
    isSemantics(hasEnabledState: true, isEnabled: previous),
    reason: 'previous',
  );
  expect(
    tester.getSemantics(find.byKey(meadowNextKey)),
    isSemantics(hasEnabledState: true, isEnabled: next),
    reason: 'next',
  );
}

Future<void> _onPhone(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  testWidgets('previous and next are disabled until a shuffle', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _pumpYear(tester);
      expect(_sceneSeed(tester), _land);
      _expectArrows(tester, previous: false, next: false);

      final int shuffled = await _press(tester, meadowShuffleKey);
      expect(shuffled, isNot(_land));
      _expectArrows(tester, previous: true, next: false);

      expect(await _press(tester, meadowPreviousKey), _land);
      _expectArrows(tester, previous: false, next: true);
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('a shuffle from the middle appends and the arrows walk the list '
      'in order', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _pumpYear(tester);
      final int a = _sceneSeed(tester);
      final int b = await _press(tester, meadowShuffleKey);
      final int c = await _press(tester, meadowShuffleKey);
      expect(<int>{a, b, c}, hasLength(3));

      expect(await _press(tester, meadowPreviousKey), b);
      expect(await _press(tester, meadowPreviousKey), a);
      final int d = await _press(tester, meadowShuffleKey);
      expect(<int>{a, b, c, d}, hasLength(4));
      _expectArrows(tester, previous: true, next: false);

      expect(await _press(tester, meadowPreviousKey), c);
      expect(await _press(tester, meadowPreviousKey), b);
      expect(await _press(tester, meadowPreviousKey), a);
      expect(await _press(tester, meadowNextKey), b);
      expect(await _press(tester, meadowNextKey), c);
      expect(await _press(tester, meadowNextKey), d);
      _expectArrows(tester, previous: true, next: false);
      await _close(tester);
    });
    semantics.dispose();
  });
}
