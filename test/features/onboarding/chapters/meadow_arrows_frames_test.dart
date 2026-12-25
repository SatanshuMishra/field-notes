import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/tokens/field_notes_colors.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/chapters/sample_year.dart';
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/features/onboarding/onboarding_swipe.dart';
import 'package:field_notes/state/repository_providers.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../settings/support/fake_settings_repository.dart';

const Size _desktop = Size(1200, 760);

final DateTime _noon = DateTime(2026, 6, 10, 12);
final DateTime _pickingDay = DateTime(sampleYearNumber, 9, 23, 12);
final SkyLocation _location = resolveSkyLocation(
  null,
  _pickingDay.timeZoneOffset,
);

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

Future<void> _untilReady(WidgetTester tester) async {
  final MeadowStageState stage = tester.state<MeadowStageState>(
    find.byType(MeadowStage),
  );
  for (int i = 0; i < 6000 && !stage.debugIsReady; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    await tester.pump(const Duration(milliseconds: 1));
  }
  expect(stage.debugIsReady, isTrue, reason: 'the meadow never finished');
  await tester.pump();
}

double _sceneOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .descendant(
            of: find.byType(MeadowStage),
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

Future<void> _untilShown(WidgetTester tester) async {
  for (int i = 0; i < 40 && _sceneOpacity(tester) < 1; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(
    _sceneOpacity(tester),
    1,
    reason: 'the meadow had not faded in when the picker was captured',
  );
}

void _expectDaySkyWithSun(WidgetTester tester) {
  final MeadowStage stage = tester.widget<MeadowStage>(
    find.byType(MeadowStage),
  );
  expect(
    stage.sky.night,
    0,
    reason: 'the picker opens on the board\'s day sky in any machine zone',
  );
  expect(
    stage.sky.sunAltitude,
    greaterThan(30),
    reason: 'the board shows the sun high over the mountains',
  );
}

void _expectBoardHeading(WidgetTester tester) {
  for (final String line in <String>[yearKicker, yearTitle]) {
    final Finder text = find.text(line, findRichText: true);
    expect(text, findsOneWidget);
    final TextStyle? style = switch (tester.widget(text)) {
      final Text plain => plain.style,
      final RichText rich => rich.text.style,
      _ => null,
    };
    expect(
      style?.color,
      FieldNotesColors.light.composerPaper,
      reason: '"$line" is cream on the board',
    );
    final Iterable<DecoratedBox> glows = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.ancestor(
              of: text,
              matching: find.byType(OnboardingSwipeLayer),
            ),
            matching: find.byType(DecoratedBox),
          ),
        )
        .where(
          (DecoratedBox box) =>
              (box.decoration as BoxDecoration?)?.boxShadow?.isNotEmpty ??
              false,
        );
    expect(glows, isEmpty, reason: '"$line" has no glow behind it');
  }
}

void main() {
  testWidgets('renders the first meadow with both arrows disabled', (
    WidgetTester tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    debugDisableShadows = false;
    try {
      tester.view.physicalSize = _desktop;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: _overrides(FakeSettingsRepository()),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: fieldNotesTheme(platform: TargetPlatform.windows),
            home: const Material(
              child: OnboardingFrame(layout: ShellLayout.sidebar),
            ),
          ),
        ),
      );
      await _settle(tester);
      await _untilReady(tester);
      await _untilShown(tester);
      _expectDaySkyWithSun(tester);
      _expectBoardHeading(tester);

      final RenderView view = tester.binding.renderViews.first;
      final OffsetLayer layer = view.debugLayer! as OffsetLayer;
      final Uint8List? png = await tester.runAsync(() async {
        final ui.Image image = await layer.toImage(Offset.zero & view.size);
        try {
          final ByteData? data = await image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          return data!.buffer.asUint8List();
        } finally {
          image.dispose();
        }
      });
      expect(png, isNotNull);
      final File target = File('build/ship_1_14/meadow-picker-first.png');
      await tester.runAsync(() async {
        await target.parent.create(recursive: true);
        await target.writeAsBytes(png!);
      });
      expect(target.existsSync(), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    } finally {
      debugDisableShadows = true;
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
