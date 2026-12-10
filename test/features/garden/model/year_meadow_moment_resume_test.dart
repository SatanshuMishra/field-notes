import 'package:field_notes/features/garden/model/year_meadow_calendar.dart';
import 'package:field_notes/features/garden/model/year_meadow_providers.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../settings/support/fake_settings_repository.dart';

Future<YearMeadowMoment> _momentAfterWaking(
  WidgetTester tester, {
  required DateTime asleep,
  required DateTime awake,
}) async {
  DateTime now = asleep;
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      skyClockProvider.overrideWithValue(() => now),
      settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
      journalSettingChangesProvider.overrideWith(
        (Ref ref) => const Stream<Map<String, String>>.empty(),
      ),
    ],
  );
  container.listen(yearMeadowMomentProvider, (_, _) {});
  await tester.pump();
  await tester.pump();
  expect(
    container.read(yearMeadowMomentProvider).requireValue,
    yearMeadowAt(asleep, picks: const <int, int>{}, replayed: const <int>{}),
  );

  for (final AppLifecycleState state in <AppLifecycleState>[
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  now = awake;
  for (final AppLifecycleState state in <AppLifecycleState>[
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
  await tester.pump();
  final YearMeadowMoment moment = await container.read(
    yearMeadowMomentProvider.future,
  );
  container.dispose();
  return moment;
}

void main() {
  testWidgets('waking past December 25 shows the 2027 button at once', (
    WidgetTester tester,
  ) async {
    final YearMeadowMoment moment = await _momentAfterWaking(
      tester,
      asleep: DateTime(2026, 12, 24, 22),
      awake: DateTime(2026, 12, 25, 9),
    );

    expect(moment.nextYearButton, NextYearButton.open);
  });

  testWidgets('waking past New Year asks for the new year at once', (
    WidgetTester tester,
  ) async {
    final YearMeadowMoment moment = await _momentAfterWaking(
      tester,
      asleep: DateTime(2026, 12, 31, 23, 30),
      awake: DateTime(2027, 1, 1, 8),
    );

    expect(moment.currentYear, 2027);
    expect(moment.needsPick, isTrue);
  });
}
