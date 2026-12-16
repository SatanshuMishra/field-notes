import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart' show FakeJournalRepository;
import '../reminders/support/fake_reminder_scheduler.dart';
import '../settings/support/fake_settings_repository.dart';

const String _today = '2026-10-01';
const int _meadowKey = 24601;

final DateTime _noon = DateTime(2026, 10, 1, 12);

ProviderContainer _container({
  String? country = 'US',
  FakeSettingsRepository? settings,
}) {
  final ProviderContainer container = ProviderContainer(
    overrides: <Override>[
      todayDateProvider.overrideWithValue(_today),
      onboardingCountryCodeProvider.overrideWithValue(country),
      settingsRepositoryProvider.overrideWithValue(
        settings ?? FakeSettingsRepository(storedValues: false),
      ),
      skyClockProvider.overrideWithValue(() => _noon),
      journalSettingChangesProvider.overrideWith(
        (Ref ref) =>
            Stream<Map<String, String>>.value(const <String, String>{}),
      ),
      journalRepositoryProvider.overrideWithValue(FakeJournalRepository()),
      reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

OnboardingController _controller(ProviderContainer container) =>
    container.read(onboardingControllerProvider.notifier);

OnboardingFlow _flow(ProviderContainer container) =>
    container.read(onboardingControllerProvider);

OnboardingChapter? _chapter(ProviderContainer container) =>
    switch (_flow(container)) {
      OnboardingFlowRunning(:final OnboardingChapter chapter) => chapter,
      OnboardingFlowHidden() || OnboardingFlowMap() => null,
    };

OnboardingDraft _draft(ProviderContainer container) =>
    (_flow(container) as OnboardingFlowRunning).draft;

void _doTask(OnboardingController controller, OnboardingChapter chapter) {
  switch (chapter) {
    case OnboardingChapter.opening:
      controller
        ..plant()
        ..markGrown();
    case OnboardingChapter.moment:
      controller.setNote('A first line');
    case OnboardingChapter.month:
      controller.setMonthFill(1);
    case OnboardingChapter.year:
      controller.setYearDay(365, scrubbed: false);
    case OnboardingChapter.day ||
        OnboardingChapter.theme ||
        OnboardingChapter.reminder ||
        OnboardingChapter.week ||
        OnboardingChapter.tour:
      return;
  }
}

ProviderContainer _startedAt(OnboardingChapter target) {
  final ProviderContainer container = _container();
  _walkTo(_controller(container)..start(), target);
  expect(_chapter(container), target);
  return container;
}

void _walkTo(OnboardingController controller, OnboardingChapter target) {
  for (final OnboardingChapter chapter in OnboardingChapter.values) {
    if (chapter == target) {
      return;
    }
    if (chapter == OnboardingChapter.year) {
      controller.next();
    }
    _doTask(controller, chapter);
    controller.next();
  }
}

Future<void> _nextAndWait(OnboardingController controller) async {
  controller.next();
  await pumpEventQueue();
}

void main() {
  test('the chapters carry their progress names and story flag in order', () {
    expect(
      <String>[
        for (final OnboardingChapter chapter in OnboardingChapter.values)
          chapter.progressName,
      ],
      <String>[
        'Opening',
        'A day',
        'A moment',
        'A month',
        'A year',
        'Theme',
        'Reminder',
        'Week',
        'The app',
      ],
    );
    expect(
      <OnboardingChapter>[
        for (final OnboardingChapter chapter in OnboardingChapter.values)
          if (chapter.isStory) chapter,
      ],
      <OnboardingChapter>[
        OnboardingChapter.opening,
        OnboardingChapter.day,
        OnboardingChapter.moment,
        OnboardingChapter.month,
        OnboardingChapter.year,
      ],
    );
  });

  test('the reminder choices map to their schedules, Not now to none', () {
    expect(
      <ReminderSchedule?>[
        for (final ReminderChoice choice in ReminderChoice.values)
          choice.schedule,
      ],
      <ReminderSchedule?>[
        ReminderSchedule.evenings,
        ReminderSchedule.middayAndEvening,
        ReminderSchedule.custom,
        null,
      ],
    );
  });

  test('choosing a custom time holds it and picks Custom time', () {
    final ProviderContainer us = _container();
    _controller(us).start();
    expect(_draft(us).customTime, ReminderTime.defaultTime);

    _controller(us).chooseCustomTime(const ReminderTime(hour: 7, minute: 15));
    expect(_draft(us).reminder, ReminderChoice.custom);
    expect(_draft(us).customTime, const ReminderTime(hour: 7, minute: 15));

    _controller(us).chooseReminder(ReminderChoice.evenings);
    expect(_draft(us).reminder, ReminderChoice.evenings);
    expect(_draft(us).customTime, const ReminderTime(hour: 7, minute: 15));
  });

  test('start captures today and the region week and opens the Opening', () {
    final ProviderContainer us = _container();
    expect(_flow(us), const OnboardingFlowHidden());
    _controller(us).start();
    expect(
      _flow(us),
      const OnboardingFlowRunning(
        chapter: OnboardingChapter.opening,
        draft: OnboardingDraft(
          entryDate: _today,
          regionWeek: WeekStart.sunday,
          week: WeekStart.sunday,
        ),
      ),
    );
    expect(_draft(us).mood, Mood.happy);
    expect(_draft(us).noteText, '');
    expect(_draft(us).noteSave, NoteSaveState.idle);
    expect(_draft(us).reminder, ReminderChoice.evenings);

    final ProviderContainer germany = _container(country: 'DE');
    _controller(germany).start();
    expect(_draft(germany).regionWeek, WeekStart.monday);
    expect(_draft(germany).week, WeekStart.monday);

    _controller(germany).chooseWeek(WeekStart.saturday);
    expect(_draft(germany).week, WeekStart.saturday);
    expect(_draft(germany).regionWeek, WeekStart.monday);
  });

  test("next is offered only once each chapter's task is done", () async {
    final ProviderContainer container = _container();
    final OnboardingController controller = _controller(container)..start();

    expect(_chapter(container), OnboardingChapter.opening);
    expect(controller.canAdvance, isFalse);
    controller.plant();
    expect(controller.canAdvance, isFalse);
    controller.markGrown();
    expect(controller.canAdvance, isTrue);
    controller.next();

    expect(_chapter(container), OnboardingChapter.day);
    expect(_draft(container).mood, Mood.happy);
    expect(controller.canAdvance, isTrue);
    controller.chooseMood(Mood.calm);
    expect(_draft(container).mood, Mood.calm);
    expect(controller.canAdvance, isTrue);
    controller.next();

    expect(_chapter(container), OnboardingChapter.moment);
    expect(controller.canAdvance, isFalse);
    controller.setNote('  ');
    expect(controller.canAdvance, isFalse);
    controller.setNote(' \n\t ');
    expect(controller.canAdvance, isFalse);
    controller.setNote(' a ');
    expect(controller.canAdvance, isTrue);
    controller.setNote('ab');
    expect(controller.canAdvance, isTrue);
    controller.next();

    expect(_chapter(container), OnboardingChapter.month);
    expect(controller.canAdvance, isFalse);
    controller.setMonthFill(0.19);
    expect(controller.canAdvance, isFalse);
    controller.setMonthFill(0.2);
    expect(controller.canAdvance, isTrue);
    controller.next();

    expect(_chapter(container), OnboardingChapter.year);
    expect(_draft(container).yearPicking, isTrue);
    expect(controller.canAdvance, isTrue);
    controller.next();
    expect(_chapter(container), OnboardingChapter.year);
    expect(_draft(container).yearPicking, isFalse);
    expect(controller.canAdvance, isFalse);
    controller.setYearDay(364, scrubbed: false);
    expect(controller.canAdvance, isFalse);
    controller.setYearDay(365, scrubbed: false);
    expect(controller.canAdvance, isTrue);

    final ProviderContainer scrubbed = _startedAt(OnboardingChapter.year);
    final OnboardingController scrubber = _controller(scrubbed);
    expect(scrubber.canAdvance, isTrue);
    scrubber.next();
    expect(scrubber.canAdvance, isFalse);
    scrubber.setYearDay(40, scrubbed: true);
    expect(scrubber.canAdvance, isTrue);
    expect(_draft(scrubbed).yearScrubbed, isTrue);
    scrubber.setYearDay(0, scrubbed: false);
    expect(scrubber.canAdvance, isTrue);

    controller.next();
    for (final OnboardingChapter chapter in <OnboardingChapter>[
      OnboardingChapter.theme,
      OnboardingChapter.reminder,
      OnboardingChapter.week,
      OnboardingChapter.tour,
    ]) {
      expect(_chapter(container), chapter);
      expect(controller.canAdvance, isTrue, reason: chapter.name);
      if (chapter != OnboardingChapter.tour) {
        await _nextAndWait(controller);
      }
    }
  });

  test(
    'moving on while picking keeps the shown land and grows the year',
    () async {
      final FakeSettingsRepository settings = FakeSettingsRepository(
        storedValues: false,
      );
      final ProviderContainer container = _container(settings: settings);
      final OnboardingController controller = _controller(container)..start();
      _walkTo(controller, OnboardingChapter.year);
      expect(_draft(container).yearPicking, isTrue);
      controller.showYearLand(4242);
      expect(_draft(container).yearLand, 4242);

      await _nextAndWait(controller);
      expect(_chapter(container), OnboardingChapter.year);
      expect(_draft(container).yearPicking, isFalse);
      expect(_draft(container).yearLand, 4242);
      expect(_draft(container).yearDay, 0);
      expect(controller.canAdvance, isFalse);
      expect(await settings.yearLands(), <int, int>{2026: 4242});

      controller.showYearLand(7);
      expect(_draft(container).yearLand, 4242);
      await _nextAndWait(controller);
      expect(_chapter(container), OnboardingChapter.year);
      expect(settings.yearLandWrites, hasLength(1));
    },
  );

  test(
    'moving on before a land shows keeps the land the year grows on now',
    () async {
      final FakeSettingsRepository settings = FakeSettingsRepository(
        storedValues: false,
      );
      final ProviderContainer container = _container(settings: settings);
      final OnboardingController controller = _controller(container)..start();
      _walkTo(controller, OnboardingChapter.year);
      expect(_draft(container).yearLand, isNull);

      await _nextAndWait(controller);
      final int land = meadowSeed(_meadowKey, 2026);
      expect(_draft(container).yearPicking, isFalse);
      expect(_draft(container).yearLand, land);
      expect(await settings.yearLands(), <int, int>{2026: land});
    },
  );

  test('skipping to setup while picking keeps the shown land', () async {
    final FakeSettingsRepository settings = FakeSettingsRepository(
      storedValues: false,
    );
    final ProviderContainer container = _container(settings: settings);
    final OnboardingController controller = _controller(container)..start();
    _walkTo(controller, OnboardingChapter.year);
    controller.showYearLand(4242);

    controller.skipToSetup();
    await pumpEventQueue();

    expect(_chapter(container), OnboardingChapter.theme);
    expect(_draft(container).yearPicking, isFalse);
    expect(await settings.yearLands(), <int, int>{2026: 4242});
  });

  test('skipping to setup before a land shows keeps the land the year grows on now', () async {
    final FakeSettingsRepository settings = FakeSettingsRepository(
      storedValues: false,
    );
    final ProviderContainer container = _container(settings: settings);
    final OnboardingController controller = _controller(container)..start();
    _walkTo(controller, OnboardingChapter.year);

    controller.skipToSetup();
    await pumpEventQueue();

    expect(_chapter(container), OnboardingChapter.theme);
    expect(await settings.yearLands(), <int, int>{
      2026: meadowSeed(_meadowKey, 2026),
    });
  });

  test('a month keeps Next once the slider has reached 20 percent', () {
    final ProviderContainer container = _startedAt(OnboardingChapter.month);
    final OnboardingController controller = _controller(container);

    expect(controller.canAdvance, isFalse);
    controller.setMonthFill(0.19);
    expect(controller.canAdvance, isFalse);
    controller.setMonthFill(0.2);
    expect(controller.canAdvance, isTrue);
    controller.setMonthFill(0);
    expect(controller.canAdvance, isTrue);
    controller.setMonthFill(0.1);
    expect(controller.canAdvance, isTrue);

    controller.back();
    expect(_chapter(container), OnboardingChapter.moment);
    controller.next();
    expect(_chapter(container), OnboardingChapter.month);
    expect(controller.canAdvance, isTrue);

    controller.start();
    _walkTo(controller, OnboardingChapter.month);
    expect(_chapter(container), OnboardingChapter.month);
    expect(controller.canAdvance, isFalse);
  });

  test('next plants on the Opening and waits for the task elsewhere', () {
    final ProviderContainer container = _container();
    final OnboardingController controller = _controller(container)..start();

    controller.next();
    expect(_chapter(container), OnboardingChapter.opening);
    expect(_draft(container).planted, isTrue);
    expect(_draft(container).grown, isFalse);
    controller.next();
    expect(_chapter(container), OnboardingChapter.opening);

    controller
      ..markGrown()
      ..next()
      ..next();
    expect(_chapter(container), OnboardingChapter.moment);
    controller.next();
    expect(_chapter(container), OnboardingChapter.moment);
  });

  test('back, goTo and skipToSetup only move where they are allowed', () async {
    final ProviderContainer container = _startedAt(OnboardingChapter.month);
    final OnboardingController controller = _controller(container);

    controller.goTo(OnboardingChapter.week);
    expect(_chapter(container), OnboardingChapter.month);
    controller.goTo(OnboardingChapter.month);
    expect(_chapter(container), OnboardingChapter.month);
    controller.goTo(OnboardingChapter.day);
    expect(_chapter(container), OnboardingChapter.day);

    controller.back();
    expect(_chapter(container), OnboardingChapter.opening);
    controller.back();
    expect(_chapter(container), OnboardingChapter.opening);

    controller.skipToSetup();
    expect(_chapter(container), OnboardingChapter.theme);
    controller.skipToSetup();
    expect(_chapter(container), OnboardingChapter.theme);

    controller.next();
    await _nextAndWait(controller);
    controller.next();
    expect(_chapter(container), OnboardingChapter.tour);
    controller.skipToSetup();
    expect(_chapter(container), OnboardingChapter.tour);
    expect(_draft(container).noteText, 'A first line');
    expect(_draft(container).planted, isTrue);
  });

  test('the map opens only when hidden and next or back closes it', () {
    final ProviderContainer container = _container();
    final OnboardingController controller = _controller(container);

    controller.closeMap();
    expect(_flow(container), const OnboardingFlowHidden());
    controller.showMap();
    expect(_flow(container), const OnboardingFlowMap());
    expect(controller.canAdvance, isTrue);
    controller.next();
    expect(_flow(container), const OnboardingFlowHidden());

    controller
      ..showMap()
      ..back();
    expect(_flow(container), const OnboardingFlowHidden());

    controller
      ..showMap()
      ..skipToSetup()
      ..goTo(OnboardingChapter.opening);
    expect(_flow(container), const OnboardingFlowMap());
    controller.closeMap();
    expect(_flow(container), const OnboardingFlowHidden());

    controller.start();
    controller.showMap();
    controller.closeMap();
    expect(_chapter(container), OnboardingChapter.opening);
  });

  test('finishing from the tour records done and hides onboarding', () async {
    final FakeSettingsRepository settings = FakeSettingsRepository(
      storedValues: false,
    );
    final ProviderContainer container = _container(settings: settings);
    final OnboardingController controller = _controller(container)..start();
    for (final OnboardingChapter chapter in OnboardingChapter.values) {
      if (chapter == OnboardingChapter.year) {
        await _nextAndWait(controller);
      }
      _doTask(controller, chapter);
      if (chapter != OnboardingChapter.tour) {
        await _nextAndWait(controller);
      }
    }
    expect(_chapter(container), OnboardingChapter.tour);

    await controller.finish();

    expect(_flow(container), const OnboardingFlowHidden());
    expect(settings.onboardingStatusWrites.last, OnboardingStatus.done);
    expect(
      container.read(onboardingGateProvider).value,
      OnboardingVisibility.hidden,
    );
  });

  test('a failed finish keeps the tour with the error', () async {
    final ProviderContainer container = _container(
      settings: FakeSettingsRepository(
        storedValues: false,
        writeError: StateError('disk full'),
      ),
    );
    final OnboardingController controller = _controller(container)..start();
    controller
      ..skipToSetup()
      ..next();
    await _nextAndWait(controller);
    controller.next();
    expect(_chapter(container), OnboardingChapter.tour);

    await controller.finish();

    expect(_chapter(container), OnboardingChapter.tour);
    expect(
      _draft(container).finishError,
      "Couldn't save your choices. Try again.",
    );
  });

  test('the draft copies by value and clears its optional fields', () {
    const OnboardingDraft base = OnboardingDraft(
      entryDate: _today,
      regionWeek: WeekStart.monday,
      week: WeekStart.monday,
    );
    final OnboardingDraft saved = base.copyWith(
      noteEntryId: () => 'entry-1',
      noteError: () => 'failed',
      finishError: () => 'not saved',
      noteSave: NoteSaveState.failed,
      petalFlower: () => FlowerKind.aster,
      monthReached: true,
      notificationsOff: true,
      yearPicking: false,
      yearLand: () => 4242,
    );
    expect(saved == base, isFalse);
    expect(saved.yearPicking, isFalse);
    expect(saved.yearLand, 4242);
    expect(saved.toString(), contains('yearLand: 4242'));
    expect(saved.noteEntryId, 'entry-1');
    expect(saved.petalFlower, FlowerKind.aster);
    expect(saved.monthReached, isTrue);
    expect(saved.notificationsOff, isTrue);
    expect(saved.toString(), contains('petalFlower: FlowerKind.aster'));
    expect(saved.toString(), contains('monthReached: true'));
    expect(saved.toString(), contains('notificationsOff: true'));
    expect(
      saved.copyWith(mood: Mood.sad),
      base.copyWith(
        mood: Mood.sad,
        noteEntryId: () => 'entry-1',
        noteError: () => 'failed',
        finishError: () => 'not saved',
        noteSave: NoteSaveState.failed,
        petalFlower: () => FlowerKind.aster,
        monthReached: true,
        notificationsOff: true,
        yearPicking: false,
        yearLand: () => 4242,
      ),
    );
    expect(
      saved.copyWith(petalFlower: () => FlowerKind.peony) == saved,
      isFalse,
    );
    final OnboardingDraft cleared = saved.copyWith(
      noteEntryId: () => null,
      noteError: () => null,
      finishError: () => null,
      noteSave: NoteSaveState.idle,
      petalFlower: () => null,
      monthReached: false,
      notificationsOff: false,
      yearPicking: true,
      yearLand: () => null,
    );
    expect(cleared, base);
    expect(cleared.hashCode, base.hashCode);
  });

  test('the petal flower follows the grown flower through the run', () {
    final ProviderContainer container = _container();
    final OnboardingController controller = _controller(container)..start();

    expect(_draft(container).petalFlower, isNull);
    controller.plant();
    expect(_draft(container).petalFlower, isNull);
    controller.markGrown();
    expect(_draft(container).petalFlower, FlowerKind.peony);
    controller.next();
    expect(_chapter(container), OnboardingChapter.day);

    controller.chooseMood(Mood.anxious);
    expect(_draft(container).petalFlower, FlowerKind.peony);
    controller.markPlantGrown(Mood.anxious);
    expect(_draft(container).petalFlower, FlowerKind.aster);

    controller.chooseMood(Mood.angry);
    expect(_draft(container).petalFlower, FlowerKind.aster);
    controller.next();
    expect(_chapter(container), OnboardingChapter.moment);
    expect(_draft(container).petalFlower, FlowerKind.redSpiderLily);

    controller.goTo(OnboardingChapter.day);
    controller.chooseMood(Mood.calm);
    controller.skipToSetup();
    expect(_chapter(container), OnboardingChapter.theme);
    expect(_draft(container).petalFlower, FlowerKind.lavender);

    controller.start();
    expect(_chapter(container), OnboardingChapter.opening);
    expect(_draft(container).petalFlower, isNull);
    controller.skipToSetup();
    expect(_draft(container).petalFlower, isNull);
  });

  test('a pick is remembered for the run and a fresh run starts unpicked', () {
    final ProviderContainer container = _startedAt(OnboardingChapter.day);
    final OnboardingController controller = _controller(container);
    expect(_draft(container).mood, Mood.happy);
    expect(_draft(container).picked, isFalse);

    controller.chooseMood(Mood.calm);
    expect(_draft(container).mood, Mood.calm);
    expect(_draft(container).picked, isTrue);
    controller
      ..back()
      ..next();
    expect(_chapter(container), OnboardingChapter.day);
    expect(_draft(container).mood, Mood.calm);
    expect(_draft(container).picked, isTrue);
    controller
      ..next()
      ..goTo(OnboardingChapter.day);
    expect(_draft(container).picked, isTrue);

    controller.start();
    expect(_draft(container).mood, Mood.happy);
    expect(_draft(container).picked, isFalse);
    expect(_draft(container).planted, isFalse);

    const OnboardingDraft base = OnboardingDraft(
      entryDate: _today,
      regionWeek: WeekStart.monday,
      week: WeekStart.monday,
    );
    final OnboardingDraft picked = base.copyWith(picked: true);
    expect(picked == base, isFalse);
    expect(picked.toString(), contains('picked: true'));
    expect(picked.copyWith(picked: false), base);
    expect(picked.copyWith(picked: false).hashCode, base.hashCode);
  });

  test(
    'the first log opens only on a written note and closes on any move',
    () async {
      final ProviderContainer container = _startedAt(OnboardingChapter.moment);
      final OnboardingController controller = _controller(container);
      expect(_draft(container).showingFirstLog, isFalse);

      controller.openFirstLog();
      expect(_draft(container).showingFirstLog, isFalse);
      controller.setNote(' \n ');
      controller.openFirstLog();
      expect(_draft(container).showingFirstLog, isFalse);

      controller.setNote('A first line');
      controller.openFirstLog();
      expect(_chapter(container), OnboardingChapter.moment);
      expect(_draft(container).showingFirstLog, isTrue);
      controller.closeFirstLog();
      expect(_chapter(container), OnboardingChapter.moment);
      expect(_draft(container).showingFirstLog, isFalse);

      controller.openFirstLog();
      await _nextAndWait(controller);
      expect(_chapter(container), OnboardingChapter.month);
      expect(_draft(container).showingFirstLog, isFalse);

      controller.back();
      expect(_chapter(container), OnboardingChapter.moment);
      expect(_draft(container).showingFirstLog, isTrue);
      controller.back();
      expect(_chapter(container), OnboardingChapter.moment);
      expect(_draft(container).showingFirstLog, isFalse);
      expect(_draft(container).noteText, 'A first line');
      controller.back();
      expect(_chapter(container), OnboardingChapter.day);
      expect(_draft(container).showingFirstLog, isFalse);

      controller.openFirstLog();
      expect(_draft(container).showingFirstLog, isFalse);
      await _nextAndWait(controller);
      controller.openFirstLog();
      expect(_draft(container).showingFirstLog, isTrue);
      controller.goTo(OnboardingChapter.day);
      expect(_chapter(container), OnboardingChapter.day);
      expect(_draft(container).showingFirstLog, isFalse);

      await _nextAndWait(controller);
      controller.openFirstLog();
      controller.skipToSetup();
      expect(_chapter(container), OnboardingChapter.theme);
      expect(_draft(container).showingFirstLog, isFalse);
      controller.openFirstLog();
      expect(_draft(container).showingFirstLog, isFalse);

      const OnboardingDraft base = OnboardingDraft(
        entryDate: _today,
        regionWeek: WeekStart.monday,
        week: WeekStart.monday,
      );
      final OnboardingDraft shown = base.copyWith(showingFirstLog: true);
      expect(shown == base, isFalse);
      expect(shown.toString(), contains('showingFirstLog: true'));
      expect(shown.copyWith(showingFirstLog: false), base);
    },
  );
}
