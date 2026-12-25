import 'package:field_notes/app/app.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/onboarding/chapters/garden_scene.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/chapters/month_chapter.dart';
import 'package:field_notes/features/onboarding/chapters/first_log_page.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../capture/core/capture_test_support.dart' show FakeNoteWriter;
import '../../settings/support/fake_settings_repository.dart';
import '../../settings/support/recording_reminder_scheduler.dart';

const Size _phone = Size(384, 832);
const Size _mac = Size(1280, 800);
const double _statusBar = 34;
const double _gestureBar = 24;

const String _kicker = 'a moment';
const String _noteTitle = 'Write a little about today.';
const String _firstLogTitle = 'Your first log.';
const String _note = 'A first line';

Future<void> _onLayout(ShellLayout layout, Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = switch (layout) {
    ShellLayout.sidebar => TargetPlatform.macOS,
    ShellLayout.bottomBar => TargetPlatform.android,
  };
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

List<Override> _overrides() {
  final Set<Object> replaced = <Object>{
    settingsRepositoryProvider,
    reminderSchedulerProvider,
  };
  return <Override>[
    for (final Override override in shellOverrides())
      if (!replaced.contains(override.origin)) override,
    settingsRepositoryProvider.overrideWithValue(
      FakeSettingsRepository(storedValues: false),
    ),
    reminderSchedulerProvider.overrideWithValue(RecordingReminderScheduler()),
    onboardingCountryCodeProvider.overrideWithValue('US'),
    noteWriterProvider.overrideWith((Ref ref) => FakeNoteWriter()),
  ];
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _rest(WidgetTester tester) async {
  await _settle(tester);
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump();
}

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  ShellLayout layout,
) async {
  final bool phone = layout == ShellLayout.bottomBar;
  tester.view.physicalSize = phone ? _phone : _mac;
  tester.view.devicePixelRatio = 1;
  if (phone) {
    tester.view.padding = const FakeViewPadding(
      top: _statusBar,
      bottom: _gestureBar,
    );
    tester.view.viewPadding = const FakeViewPadding(
      top: _statusBar,
      bottom: _gestureBar,
    );
  } else {
    tester.view.resetPadding();
    tester.view.resetViewPadding();
  }
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(),
      child: const FieldNotesApp(),
    ),
  );
  await _settle(tester);
  return ProviderScope.containerOf(tester.element(find.byType(AppShell)));
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

OnboardingController _controller(ProviderContainer container) =>
    container.read(onboardingControllerProvider.notifier);

OnboardingFlowRunning _running(ProviderContainer container) =>
    container.read(onboardingControllerProvider) as OnboardingFlowRunning;

Future<void> _openMoment(
  WidgetTester tester,
  ProviderContainer container, {
  String note = '',
}) async {
  _controller(container)
    ..plant()
    ..markGrown()
    ..next()
    ..next();
  if (note.isNotEmpty) {
    _controller(container).setNote(note);
  }
  await _rest(tester);
  expect(_running(container).chapter, OnboardingChapter.moment);
}

Future<void> _fling(WidgetTester tester, Finder from, double dx) async {
  await tester.flingFrom(tester.getCenter(from), Offset(dx, 0), 800);
  await _rest(tester);
}

void _expectOnFirstLog(
  WidgetTester tester,
  ProviderContainer container, {
  required String reason,
}) {
  expect(find.text(_firstLogTitle), findsOneWidget, reason: reason);
  expect(find.text(_noteTitle), findsNothing, reason: reason);
  expect(find.byType(EditableText), findsNothing, reason: reason);
  expect(find.byType(FirstLogPage), findsOneWidget, reason: reason);
  expect(_running(container).chapter, OnboardingChapter.moment, reason: reason);
  expect(_running(container).draft.showingFirstLog, isTrue, reason: reason);
  expect(_running(container).draft.noteText, _note, reason: reason);
}

void _expectOnNote(
  WidgetTester tester,
  ProviderContainer container, {
  required String reason,
}) {
  expect(find.text(_noteTitle), findsOneWidget, reason: reason);
  expect(find.text(_firstLogTitle), findsNothing, reason: reason);
  expect(find.byType(EditableText), findsOneWidget, reason: reason);
  expect(
    tester.widget<EditableText>(find.byType(EditableText)).controller.text,
    _note,
    reason: reason,
  );
  expect(_running(container).chapter, OnboardingChapter.moment, reason: reason);
  expect(_running(container).draft.showingFirstLog, isFalse, reason: reason);
}

void main() {
  for (final double scale in <double>[1, 1.3]) {
    testWidgets('on a short phone the note field keeps a visible line above '
        'the keyboard at text scale $scale', (WidgetTester tester) async {
      const Size short = Size(360, 640);
      const double keyboard = 300;
      await _onLayout(ShellLayout.bottomBar, () async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final ProviderContainer container = await _pumpApp(
          tester,
          ShellLayout.bottomBar,
        );
        tester.view.physicalSize = short;
        await _openMoment(tester, container);
        tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
        tester.view.padding = const FakeViewPadding(top: _statusBar);
        await _settle(tester);
        await tester.enterText(find.byKey(momentFieldKey), 'Fog at nine.');
        await _settle(tester);

        final double above = short.height - keyboard;
        final Rect bar = tester.getRect(find.byKey(onboardingControlBarKey));
        final Rect field = tester.getRect(find.byKey(momentFieldKey));
        expect(tester.takeException(), isNull);
        expect(bar.bottom, lessThanOrEqualTo(above));
        expect(field.height, greaterThanOrEqualTo(28 * scale - 0.5));
        expect(field.top, greaterThanOrEqualTo(_statusBar));
        expect(field.bottom, lessThanOrEqualTo(bar.top));
        await _unmount(tester);
      });
    });
  }

  testWidgets('on the phone the controls and the field rise above the '
      'keyboard', (WidgetTester tester) async {
    const double keyboard = 300;
    await _onLayout(ShellLayout.bottomBar, () async {
      final ProviderContainer container = await _pumpApp(
        tester,
        ShellLayout.bottomBar,
      );
      _controller(container).chooseMood(Mood.calm);
      await _openMoment(tester, container);
      tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
      tester.view.padding = const FakeViewPadding(top: _statusBar);
      await _settle(tester);

      final double above = _phone.height - keyboard;
      final Rect bar = tester.getRect(find.byKey(onboardingControlBarKey));
      expect(bar.bottom, above - 8);
      final Rect field = tester.getRect(find.byKey(momentFieldKey));
      expect(field.bottom, lessThan(bar.top));
      expect(field.top, greaterThan(_statusBar));
      expect(
        tester.getRect(find.byKey(gardenSoilKey)).top,
        lessThan(above),
        reason: 'the hill stays in view above the keyboard',
      );

      tester.view.resetViewInsets();
      tester.view.padding = const FakeViewPadding(
        top: _statusBar,
        bottom: _gestureBar,
      );
      await _settle(tester);
      expect(
        tester.getRect(find.byKey(onboardingControlBarKey)).bottom,
        _phone.height - _gestureBar - 8,
      );
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });
  });

  testWidgets('the write page sets its heading and field on the page', (
    WidgetTester tester,
  ) async {
    await _onLayout(ShellLayout.bottomBar, () async {
      final ProviderContainer container = await _pumpApp(
        tester,
        ShellLayout.bottomBar,
      );
      await _openMoment(tester, container);
      expect(tester.getRect(find.text(_kicker)).top, _statusBar + 48);
      final Rect title = tester.getRect(find.text(_noteTitle));
      final Rect field = tester.getRect(find.byKey(momentFieldKey));
      expect(field.top, greaterThan(title.bottom));
      expect(field.left, 20);
      expect(field.right, _phone.width - 20);
      final EditableText editable = tester.widget<EditableText>(
        find.byType(EditableText),
      );
      expect(editable.expands, isTrue);
      expect(editable.maxLines, isNull);
      expect(editable.style.fontSize, 18);
      expect(
        editable.style.fontSize! * editable.style.height!,
        moreOrLessEquals(28),
      );
      expect(tester.takeException(), isNull);
      await _unmount(tester);
    });

    await _onLayout(ShellLayout.sidebar, () async {
      final ProviderContainer container = await _pumpApp(
        tester,
        ShellLayout.sidebar,
      );
      await _openMoment(tester, container, note: 'The fog lifted');
      await _rest(tester);
      final Rect frame = tester.getRect(find.byType(OnboardingFrame));
      expect(tester.getRect(find.text(_kicker)).top - frame.top, 52);
      final Rect field = tester.getRect(find.byKey(momentFieldKey));
      expect(field.width, lessThanOrEqualTo(690));
      expect(field.center.dx, moreOrLessEquals(frame.center.dx, epsilon: 1));
      expect(find.text('There’s no wrong way to say it.'), findsOneWidget);
      await _unmount(tester);
    });
  });

  testWidgets('the first log follows the note and going back retraces both', (
    WidgetTester tester,
  ) async {
    await _onLayout(ShellLayout.bottomBar, () async {
      final ProviderContainer container = await _pumpApp(
        tester,
        ShellLayout.bottomBar,
      );
      await _openMoment(tester, container, note: _note);
      _expectOnNote(tester, container, reason: 'note');

      await tester.tap(find.byKey(onboardingPrimaryKey));
      await _rest(tester);
      _expectOnFirstLog(tester, container, reason: 'after Keep this');
      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byKey(onboardingProgressKey),
            matching: find.bySemanticsLabel('A moment'),
          ),
        ),
        isSemantics(label: 'A moment', isSelected: true),
      );
      expect(tester.getRect(find.text(_kicker)).top, _statusBar + 48);

      await _fling(tester, find.text(_firstLogTitle), -120);
      expect(_running(container).chapter, OnboardingChapter.month);
      expect(find.byType(MonthChapter), findsOneWidget);

      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      _expectOnFirstLog(tester, container, reason: 'back from Calendar');
      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      _expectOnNote(tester, container, reason: 'back from the first log');

      await _fling(tester, find.text(_noteTitle), -120);
      _expectOnFirstLog(tester, container, reason: 'swiped on again');
      await _fling(tester, find.text(_firstLogTitle), -120);
      expect(_running(container).chapter, OnboardingChapter.month);
      await _fling(tester, find.text('Give it a few weeks.'), 120);
      _expectOnFirstLog(tester, container, reason: 'swiped back');
      await _fling(tester, find.text(_firstLogTitle), 120);
      _expectOnNote(tester, container, reason: 'swiped back again');
      await _fling(tester, find.text(_noteTitle), 120);
      expect(_running(container).chapter, OnboardingChapter.day);
      await _unmount(tester);
    });

    await _onLayout(ShellLayout.sidebar, () async {
      final ProviderContainer container = await _pumpApp(
        tester,
        ShellLayout.sidebar,
      );
      await _openMoment(tester, container, note: _note);
      await tester.tap(find.byKey(onboardingPrimaryKey));
      await _rest(tester);
      _expectOnFirstLog(tester, container, reason: 'desktop Keep this');
      await tester.tap(find.byKey(onboardingPrimaryKey));
      await _rest(tester);
      expect(_running(container).chapter, OnboardingChapter.month);
      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      _expectOnFirstLog(tester, container, reason: 'desktop back');
      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      _expectOnNote(tester, container, reason: 'desktop back again');
      await _unmount(tester);
    });
  });
}
