import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/onboarding/onboarding_controls.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import '../capture/core/capture_test_support.dart' show FakeNoteWriter;
import '../settings/support/fake_settings_repository.dart';
import '../settings/support/recording_reminder_scheduler.dart';

const Size _phone = Size(384, 832);
final DateTime _noon = DateTime(2026, 6, 10, 12);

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
    skyClockProvider.overrideWithValue(() => _noon),
  ];
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _onPhone(
  WidgetTester tester,
  Future<void> Function() body, {
  bool reducedMotion = false,
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  try {
    tester.view.physicalSize = _phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: _overrides(),
        child: MaterialApp(
          theme: fieldNotesTheme(platform: TargetPlatform.android),
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reducedMotion),
            child: child!,
          ),
          home: const OnboardingHost(child: SizedBox.expand()),
        ),
      ),
    );
    await _settle(tester);
    expect(_chapter(tester), OnboardingChapter.opening);
    await body();
    await tester.pumpWidget(const SizedBox.shrink());
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OnboardingHost)));

OnboardingController _controller(WidgetTester tester) =>
    _container(tester).read(onboardingControllerProvider.notifier);

OnboardingChapter _chapter(WidgetTester tester) => (_container(
  tester,
).read(onboardingControllerProvider) as OnboardingFlowRunning).chapter;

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

Future<void> _arriveAt(WidgetTester tester, OnboardingChapter target) async {
  final OnboardingController controller = _controller(tester);
  while (_chapter(tester) != target) {
    _doTask(controller, _chapter(tester));
    controller.next();
    await tester.pump();
  }
}

Future<void> _walkTo(WidgetTester tester, OnboardingChapter target) async {
  await _arriveAt(tester, target);
  await _settle(tester);
}

Finder get _forward => find.byKey(onboardingPrimaryKey);

Finder get _back => find.byKey(onboardingBackKey);

Finder _middle(String text) => find.descendant(
  of: find.byKey(onboardingCueKey),
  matching: find.text(text),
);

Finder get _coralFace => find.descendant(
  of: _forward,
  matching: find.byWidgetPredicate(
    (Widget widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).color == Palette.coral,
  ),
);

double _arrowOffset(WidgetTester tester) => tester
    .widget<Transform>(find.byKey(onboardingForwardArrowKey))
    .transform
    .getTranslation()
    .x;

Set<Element> _glassAround(Finder finder) => find
    .ancestor(of: finder, matching: find.byType(GlassSurface))
    .evaluate()
    .toSet();

void main() {
  testWidgets('a ready page shows a coral forward circle that moves on when '
      'tapped', (WidgetTester tester) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.theme);
      expect(
        tester.getSemantics(_forward),
        isSemantics(
          label: onboardingContinueLabel,
          isButton: true,
          hasEnabledState: true,
          isEnabled: true,
        ),
      );
      expect(_coralFace, findsOneWidget);
      await tester.tap(_forward);
      await _settle(tester);
      expect(_chapter(tester), OnboardingChapter.reminder);
    });
  });

  testWidgets('swiping still moves on beside the forward circle', (
    WidgetTester tester,
  ) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.theme);
      expect(_forward, findsOneWidget);
      final Rect page = tester.getRect(find.byType(OnboardingFrame));
      await tester.flingFrom(
        Offset(page.center.dx, page.top + 110),
        const Offset(-300, 0),
        800,
      );
      await _settle(tester);
      expect(_chapter(tester), OnboardingChapter.reminder);
    });
  });

  testWidgets('a waiting page shows a faint forward circle and names its '
      'task', (WidgetTester tester) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.month);
      expect(
        tester.getSemantics(_forward),
        isSemantics(hasEnabledState: true, isEnabled: false),
      );
      expect(_coralFace, findsNothing);
      await tester.tap(_forward);
      await _settle(tester);
      expect(_chapter(tester), OnboardingChapter.month);
      expect(_middle('Drag the slider below'), findsOneWidget);
      final TextStyle style = tester
          .widget<Text>(_middle('Drag the slider below'))
          .style!;
      expect(style.fontFamily, TypographyTokens.serif);
      expect(style.fontStyle, FontStyle.italic);
      expect(find.textContaining('swipe to continue'), findsNothing);
    });
  });

  testWidgets('the waiting write page holds Keep this and counts no words', (
    WidgetTester tester,
  ) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.moment);
      expect(
        tester.getSemantics(_forward),
        isSemantics(
          label: onboardingKeepThisLabel,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      expect(_coralFace, findsNothing);
      await tester.tap(_forward);
      await _settle(tester);
      expect(_chapter(tester), OnboardingChapter.moment);
      expect(
        (_container(tester).read(
          onboardingControllerProvider,
        ) as OnboardingFlowRunning).draft.showingFirstLog,
        isFalse,
      );
      expect(find.byKey(onboardingCueKey), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(onboardingWordCountKey),
          matching: find.text('0 words'),
          matchRoot: true,
        ),
        findsOneWidget,
      );
      expect(find.textContaining('swipe to continue'), findsNothing);
    });
  });

  testWidgets('each waiting page names its task in sentence case', (
    WidgetTester tester,
  ) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.month);
      expect(_middle('Drag the slider below'), findsOneWidget);
      await _walkTo(tester, OnboardingChapter.year);
      await tester.tap(_forward);
      await _settle(tester);
      expect(_chapter(tester), OnboardingChapter.year);
      expect(_middle('Let the year grow'), findsOneWidget);
    });
  });

  testWidgets('the opening page has no back circle and the last page reads '
      'Start journaling', (WidgetTester tester) async {
    await _onPhone(tester, () async {
      expect(_back, findsNothing);
      expect(find.bySemanticsLabel(onboardingBackLabel), findsNothing);
      await _walkTo(tester, OnboardingChapter.tour);
      expect(
        find.descendant(of: _forward, matching: find.text('Start journaling')),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(_forward),
        isSemantics(label: 'Start journaling', isEnabled: true),
      );
      expect(_coralFace, findsOneWidget);
    });
  });

  testWidgets('the meadow page puts each circle on its own glass with no bar', (
    WidgetTester tester,
  ) async {
    await _onPhone(tester, () async {
      await _walkTo(tester, OnboardingChapter.year);
      final Set<Element> backGlass = _glassAround(_back);
      final Set<Element> forwardGlass = _glassAround(_forward);
      expect(backGlass, hasLength(1));
      expect(forwardGlass, hasLength(1));
      expect(backGlass.intersection(forwardGlass), isEmpty);
    });
  });

  testWidgets('the forward arrow nudges twice in the first 1.2 s of every '
      '6 s', (WidgetTester tester) async {
    await _onPhone(tester, () async {
      await _arriveAt(tester, OnboardingChapter.theme);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_arrowOffset(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_arrowOffset(tester), greaterThan(0));
      await tester.pump(const Duration(milliseconds: 1100));
      expect(_arrowOffset(tester), 0);
      await tester.pump(const Duration(milliseconds: 4300));
      expect(_arrowOffset(tester), greaterThan(0));
    });
  });

  testWidgets('reduced motion keeps the forward arrow still', (
    WidgetTester tester,
  ) async {
    await _onPhone(tester, reducedMotion: true, () async {
      await _arriveAt(tester, OnboardingChapter.theme);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(_arrowOffset(tester), 0);
      await tester.pump(const Duration(milliseconds: 600));
      expect(_arrowOffset(tester), 0);
    });
  });
}
