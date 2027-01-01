import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart';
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
const int _readyFrames = 6000;
const String _hintLabel =
    'Pick the meadow you like. Not quite right? Shuffle for a new one.';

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

Future<void> _pumpYear(
  WidgetTester tester, {
  required FakeSettingsRepository settings,
  bool reduceMotion = false,
  ValueListenable<bool>? shown,
}) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  const Widget frame = OnboardingFrame(layout: ShellLayout.bottomBar);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(settings),
      child: MaterialApp(
        theme: fieldNotesTheme(platform: TargetPlatform.android),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Material(
          child: shown == null
              ? frame
              : ValueListenableBuilder<bool>(
                  valueListenable: shown,
                  builder: (BuildContext context, bool on, Widget? child) =>
                      on ? frame : const SizedBox.shrink(),
                ),
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
}

Future<void> _untilPicking(WidgetTester tester) async {
  for (
    int frame = 0;
    frame < 20 && find.byKey(meadowShuffleTurnKey).evaluate().isEmpty;
    frame++
  ) {
    await tester.pump();
  }
  expect(find.byKey(meadowShuffleTurnKey), findsOneWidget);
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
  await tester.pump();
}

Future<void> _onPhone(Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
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

OnboardingFlowRunning _running(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OnboardingFrame)))
            .read(onboardingControllerProvider)
        as OnboardingFlowRunning;

int _sceneSeed(WidgetTester tester) =>
    tester.widget<MeadowStage>(find.byType(MeadowStage)).seed;

double _turn(WidgetTester tester) => tester
    .widget<RotationTransition>(find.byKey(meadowShuffleTurnKey))
    .turns
    .value;

Finder get _forward => find.byKey(onboardingPrimaryKey);

Finder _middle(String text) => find.descendant(
  of: find.byKey(onboardingCueKey),
  matching: find.text(text),
);

void main() {
  testWidgets(
    'the meadow chapter heads with your meadow over Your flowers grow here, '
    'all year.',
    (WidgetTester tester) async {
      await _onPhone(() async {
        await _pumpYear(tester, settings: FakeSettingsRepository());
        await _settle(tester);
        expect(find.text('your meadow'), findsOneWidget);
        expect(find.text('Your flowers grow here, all year.'), findsOneWidget);
        await _close(tester);
      });
    },
  );

  testWidgets('the picking controls are named circles at least 48 points '
      'wide', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _pumpYear(tester, settings: FakeSettingsRepository());
      await _settle(tester);
      for (final (Key key, String label, bool enabled) in <(Key, String, bool)>[
        (meadowPreviousKey, 'Previous meadow', false),
        (meadowShuffleKey, 'A random meadow', true),
        (meadowNextKey, 'Next meadow', false),
        (meadowSkyKey, 'Show it at night', true),
      ]) {
        expect(
          tester.getSemantics(find.byKey(key)),
          isSemantics(
            label: label,
            isButton: true,
            hasEnabledState: true,
            isEnabled: enabled,
          ),
          reason: label,
        );
        final Size size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48), reason: label);
        expect(size.height, greaterThanOrEqualTo(48), reason: label);
      }
      expect(find.text('A random meadow'), findsNothing);
      await tester.longPress(find.byKey(meadowShuffleKey));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('A random meadow'), findsOneWidget);
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('the hint teaches the shuffle', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _pumpYear(tester, settings: FakeSettingsRepository());
      await _settle(tester);
      final Finder hint = find.byKey(meadowPickHintKey);
      for (final String part in <String>[
        'Pick the meadow you like.',
        'Not quite right? Shuffle',
        ' for a new one.',
      ]) {
        expect(
          find.descendant(
            of: hint,
            matching: find.textContaining(part, findRichText: true),
          ),
          findsOneWidget,
          reason: part,
        );
      }
      expect(
        find.descendant(
          of: hint,
          matching: find.byWidgetPredicate(
            (Widget widget) =>
                widget is MeadowGlyph && identical(widget.path, meadowShuffle),
          ),
        ),
        findsOneWidget,
      );
      expect(tester.getSemantics(hint), isSemantics(label: _hintLabel));
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('Next meadow returns to the shuffled candidate after Previous', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      await _pumpYear(tester, settings: FakeSettingsRepository());
      await _settle(tester);
      expect(_sceneSeed(tester), _land);
      await tester.tap(find.byKey(meadowShuffleKey));
      await _settle(tester);
      final int shuffled = _sceneSeed(tester);
      expect(shuffled, isNot(_land));
      expect(
        tester.getSemantics(find.byKey(meadowPreviousKey)),
        isSemantics(hasEnabledState: true, isEnabled: true),
      );
      await tester.tap(find.byKey(meadowPreviousKey));
      await _settle(tester);
      expect(_sceneSeed(tester), _land);
      await tester.tap(find.byKey(meadowNextKey));
      await _settle(tester);
      expect(_sceneSeed(tester), shuffled);
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('moving on keeps the shown land for this year and grows the '
      'year', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    await _onPhone(() async {
      final FakeSettingsRepository settings = FakeSettingsRepository();
      await _pumpYear(tester, settings: settings);
      await _settle(tester);
      await tester.tap(find.byKey(meadowShuffleKey));
      await _settle(tester);
      final int picked = _sceneSeed(tester);
      expect(picked, isNot(_land));
      await tester.tap(_forward);
      await _settle(tester);
      expect(await settings.yearLands(), <int, int>{2026: picked});
      expect(_running(tester).chapter, OnboardingChapter.year);
      expect(_middle('Let the year grow'), findsOneWidget);
      expect(
        tester.getSemantics(_forward),
        isSemantics(hasEnabledState: true, isEnabled: false),
      );
      expect(_sceneSeed(tester), picked);

      await _untilReady(tester);
      await tester.pump(const Duration(seconds: 12));
      await tester.pump();
      expect(_running(tester).draft.yearDay, 365);
      expect(_sceneSeed(tester), picked);
      expect(
        tester.getSemantics(_forward),
        isSemantics(hasEnabledState: true, isEnabled: true),
      );
      await _close(tester);
    });
    semantics.dispose();
  });

  testWidgets('swiping while picking keeps the land and grows the year', (
    WidgetTester tester,
  ) async {
    await _onPhone(() async {
      final FakeSettingsRepository settings = FakeSettingsRepository();
      await _pumpYear(tester, settings: settings);
      await _settle(tester);
      final Rect title = tester.getRect(
        find.text('Your flowers grow here, all year.'),
      );
      final Rect page = tester.getRect(find.byType(OnboardingFrame));
      await tester.flingFrom(
        Offset(page.center.dx, title.center.dy),
        const Offset(-300, 0),
        800,
      );
      await _settle(tester);
      expect(await settings.yearLands(), <int, int>{2026: _land});
      expect(_running(tester).chapter, OnboardingChapter.year);
      expect(_middle('Let the year grow'), findsOneWidget);
      await _close(tester);
    });
  });

  testWidgets('the shuffle glyph turns once the first time a picking page '
      'opens', (WidgetTester tester) async {
    await _onPhone(() async {
      final ValueNotifier<bool> shown = ValueNotifier<bool>(true);
      addTearDown(shown.dispose);
      await _pumpYear(tester, settings: FakeSettingsRepository(), shown: shown);
      await _untilPicking(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_turn(tester), inExclusiveRange(0, 1), reason: 'first opening');
      await tester.pump(const Duration(milliseconds: 300));
      expect(_turn(tester), 0, reason: 'first opening ends level');

      shown.value = false;
      await tester.pump();
      expect(find.byType(YearChapter), findsNothing);
      shown.value = true;
      await _untilPicking(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_turn(tester), 0, reason: 'second opening in the same run');
      await _close(tester);

      await _pumpYear(
        tester,
        settings: FakeSettingsRepository(),
        reduceMotion: true,
      );
      await _untilPicking(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_turn(tester), 0, reason: 'reduced motion');
      await _close(tester);
    });
  });
}
