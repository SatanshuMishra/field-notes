import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/repositories/journal_repository.dart';
import 'package:field_notes/domain/services/streak_service.dart';
import 'package:field_notes/features/garden/model/meadow_key_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/features/settings/spell_check_availability.dart';
import 'package:field_notes/features/streak/journaled_dates_provider.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/settings/support/fake_settings_repository.dart';
import '../../features/settings/support/recording_reminder_scheduler.dart';
import '../../support/sync_overrides.dart';
import '../../support/update_overrides.dart';

const List<String> _journaledDates = <String>[];
const int _meadowKey = 24601;

DateTime shellSkyClock() => DateTime(2026, 6, 10, 12);

class FakeJournalRepository implements JournalRepository {
  @override
  Stream<List<Day>> watchAllDays() => Stream<List<Day>>.value(const <Day>[]);

  @override
  Stream<List<Day>> watchDaysInMonth({required int year, required int month}) =>
      Stream<List<Day>>.value(const <Day>[]);

  @override
  Stream<Day?> watchDayForDate(String date) => Stream<Day?>.value(null);

  @override
  Stream<List<Entry>> watchEntriesForDate(String date) =>
      Stream<List<Entry>>.value(const <Entry>[]);

  @override
  Stream<List<Entry>> watchEntriesForDay(String dayId) =>
      Stream<List<Entry>>.value(const <Entry>[]);

  @override
  Stream<List<Entry>> watchVoiceEntriesWithoutPeaks() =>
      Stream<List<Entry>>.value(const <Entry>[]);

  @override
  Stream<List<EntryPhoto>> watchPhotosForEntry(String entryId) =>
      Stream<List<EntryPhoto>>.value(const <EntryPhoto>[]);

  @override
  Future<List<Day>> onThisDay({required int month, required int day}) async =>
      const <Day>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<Override> shellOverrides({DateTime Function()? skyClock}) => <Override>[
  journalRepositoryProvider.overrideWithValue(FakeJournalRepository()),
  settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
  journaledDatesProvider.overrideWith(
    (_) => Stream<List<String>>.value(_journaledDates),
  ),
  journalEntryCountsProvider.overrideWith(
    (_) => Stream<Map<String, int>>.value(<String, int>{
      for (final String date in _journaledDates) date: 1,
    }),
  ),
  streakDaysProvider.overrideWith(
    (_) => Stream<List<StreakDay>>.value(const <StreakDay>[]),
  ),
  meadowKeyProvider.overrideWith((_) async => _meadowKey),
  searchAllEntriesProvider.overrideWith(
    (_) => Stream<List<Entry>>.value(const <Entry>[]),
  ),
  reminderClockProvider.overrideWithValue(() => DateTime(2026, 7, 20, 9)),
  reminderSchedulerProvider.overrideWithValue(RecordingReminderScheduler()),
  spellCheckAvailabilityProvider.overrideWithValue(
    const AsyncValue<SpellCheckAvailability>.data(
      SpellCheckAvailability.available,
    ),
  ),
  ...syncOffOverrides(),
  ...updateQuietOverrides(),
  if (skyClock != null) skyClockProvider.overrideWithValue(skyClock),
];

Future<void> pumpShell(
  WidgetTester tester,
  Widget child, {
  TargetPlatform platform = TargetPlatform.macOS,
  Size surface = const Size(1200, 900),
  List<Override> overrides = const <Override>[],
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        ...shellOverrides(
          skyClock:
              overrides.any(
                (Override override) => override.origin == skyClockProvider,
              )
              ? null
              : shellSkyClock,
        ),
        ...overrides,
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform, brightness: brightness),
        home: child,
      ),
    ),
  );
  await tester.pump();
}
