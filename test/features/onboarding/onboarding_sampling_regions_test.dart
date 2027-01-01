import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/database/app_database.dart' as db;
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/chapters/sample_year.dart';
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_controls.dart';
import 'package:field_notes/features/onboarding/onboarding_frame.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import '../capture/core/capture_test_support.dart' show newTestDatabase;
import '../settings/support/fake_settings_repository.dart';

const Size _sidebarWindow = Size(1280, 800);
const Size _bottomBarWindow = Size(360, 740);
const Size _landscapePhoneWindow = Size(740, 360);
const int _readyFrames = 6000;
const Duration _overlayFade = Duration(seconds: 2);

final DateTime _noon = DateTime(2026, 6, 10, 12);
final SkyLocation _location = resolveSkyLocation(null, Duration.zero);

Size _windowOf(ShellLayout layout) => switch (layout) {
  ShellLayout.sidebar => _sidebarWindow,
  ShellLayout.bottomBar => _bottomBarWindow,
};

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

Future<db.AppDatabase> _pump(
  WidgetTester tester,
  ShellLayout layout, {
  required OnboardingChapter chapter,
  required Widget home,
  bool yearPicking = true,
  Size? window,
}) async {
  tester.view.physicalSize = window ?? _windowOf(layout);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db.AppDatabase database = newTestDatabase();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: <Override>[
        for (final Override override in shellOverrides())
          if (override.origin != journalRepositoryProvider &&
              override.origin != settingsRepositoryProvider)
            override,
        journalRepositoryProvider.overrideWithValue(
          DriftJournalRepository(database, recorder: ChangeRecorder(database)),
        ),
        settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
        skyClockProvider.overrideWithValue(() => _noon),
        skyLocationProvider.overrideWith((Ref ref) async => _location),
        journalSettingChangesProvider.overrideWith(
          (Ref ref) =>
              Stream<Map<String, String>>.value(const <String, String>{}),
        ),
        onboardingCountryCodeProvider.overrideWithValue('US'),
        onboardingControllerProvider.overrideWithBuild(
          (Ref ref, OnboardingController controller) => OnboardingFlowRunning(
            chapter: chapter,
            draft: OnboardingDraft(
              entryDate: '2026-06-10',
              regionWeek: WeekStart.sunday,
              week: WeekStart.sunday,
              yearPicking: yearPicking,
              yearLand: yearPicking ? null : sampleMeadowSeed,
            ),
          ),
        ),
      ],
      child: MaterialApp(
        theme: fieldNotesTheme(platform: defaultTargetPlatform),
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Material(child: home),
      ),
    ),
  );
  for (int frame = 0; frame < 6; frame++) {
    await tester.pump();
  }
  await tester.pump(const Duration(milliseconds: 700));
  return database;
}

Future<void> _close(WidgetTester tester, db.AppDatabase database) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  await database.close();
}

Future<void> _untilMeadowReady(WidgetTester tester) async {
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
  await tester.pump(_overlayFade);
}

bool _inEnabledRegion(Element element) {
  bool found = false;
  element.visitAncestorElements((Element ancestor) {
    final Widget widget = ancestor.widget;
    found = widget is GlassSamplingRegion && widget.enabled;
    return !found;
  });
  return found;
}

List<Element> _glassOf(Finder control) => <Element>{
  ...find
      .descendant(of: control, matching: find.byType(BackdropFilter))
      .evaluate(),
  ...find
      .ancestor(of: control, matching: find.byType(BackdropFilter))
      .evaluate(),
  ...find
      .descendant(
        of: find.ancestor(of: control, matching: find.byType(GlassSurface)),
        matching: find.byType(BackdropFilter),
      )
      .evaluate(),
}.toList();

void _expectInEnabledRegion(Finder control, String what) {
  final List<Element> glass = _glassOf(control);
  expect(glass, isNotEmpty, reason: '$what shows no glass');
  for (final Element panel in glass) {
    expect(_inEnabledRegion(panel), isTrue, reason: '$what sits outside');
  }
}

void _expectOutsideEnabledRegions(Finder control, String what) {
  final List<Element> glass = _glassOf(control);
  expect(glass, isNotEmpty, reason: '$what shows no glass');
  for (final Element panel in glass) {
    expect(_inEnabledRegion(panel), isFalse, reason: '$what sits inside');
  }
}

List<RenderGlassSamplingRegion> _enabledRegions(WidgetTester tester) => tester
    .renderObjectList<RenderGlassSamplingRegion>(
      find.byType(GlassSamplingRegion),
    )
    .where((RenderGlassSamplingRegion region) => region.enabled)
    .toList();

void _expectSmallRegions(WidgetTester tester, ShellLayout layout) {
  final List<RenderGlassSamplingRegion> regions = _enabledRegions(tester);
  expect(regions, isNotEmpty, reason: '$layout draws no region');
  for (final RenderGlassSamplingRegion region in regions) {
    final Rect? painted = region.lastPaintedRegion;
    expect(painted, isNotNull, reason: '$layout region never painted');
    expect(
      painted!.height,
      lessThan(_windowOf(layout).height / 2),
      reason: '$layout region $painted',
    );
  }
}

void _expectNoDrawnRegionTallerThanHalf(WidgetTester tester, Size window) {
  final List<RenderGlassSamplingRegion> regions = _enabledRegions(tester);
  expect(regions, isNotEmpty);
  for (final RenderGlassSamplingRegion region in regions) {
    final Rect? painted = region.lastPaintedRegion;
    if (painted != null) {
      expect(
        painted.height,
        lessThanOrEqualTo(window.height / 2),
        reason: 'landscape region $painted',
      );
    }
  }
}

void _expectRegionHugsCluster(WidgetTester tester, Finder cluster) {
  final RenderGlassSamplingRegion region = tester
      .renderObject<RenderGlassSamplingRegion>(
        find.ancestor(of: cluster, matching: find.byType(GlassSamplingRegion)),
      );
  expect(
    region.lastPaintedRegion,
    glassSamplingBounds(
      tester.getRect(cluster),
      devicePixelRatio: tester.view.devicePixelRatio,
    ),
  );
}

Rect _windowRectOf(RenderBox box) =>
    MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);

List<RenderBox> _paintedBelow(
  RenderObject root,
  bool Function(RenderBox box) paints,
) {
  final List<RenderBox> found = <RenderBox>[];
  void visit(RenderObject node) {
    if (node is RenderBox && paints(node)) {
      found.add(node);
      return;
    }
    node.visitChildren(visit);
  }

  root.visitChildren(visit);
  return found;
}

bool _paintsContent(RenderBox box) =>
    box is RenderBackdropFilter ||
    box is RenderParagraph ||
    box is RenderDecoratedBox ||
    box is RenderCustomPaint ||
    box is RenderImage;

void _expectDrawnRegionsHugWhatTheyHold(WidgetTester tester, String where) {
  final double ratio = tester.view.devicePixelRatio;
  final Rect window = Offset.zero & tester.view.physicalSize / ratio;
  for (final RenderGlassSamplingRegion region in _enabledRegions(tester)) {
    final Rect? painted = region.lastPaintedRegion;
    if (painted == null) {
      continue;
    }
    final List<RenderBox> glass = _paintedBelow(
      region,
      (RenderBox box) => box is RenderBackdropFilter,
    );
    final List<RenderBox> text = _paintedBelow(
      region,
      (RenderBox box) => box is RenderBackdropFilter || box is RenderParagraph,
    ).whereType<RenderParagraph>().toList();
    expect(glass.length, greaterThanOrEqualTo(2), reason: '$where $painted');
    final Rect held = <RenderBox>[
      ...glass,
      ...text,
    ].map(_windowRectOf).reduce((Rect a, Rect b) => a.expandToInclude(b));
    expect(
      painted.intersect(window),
      glassSamplingBounds(held, devicePixelRatio: ratio).intersect(window),
      reason: '$where region grows more than the glass and text it holds',
    );
    for (final RenderBox content in _paintedBelow(region, _paintsContent)) {
      final Rect drawn = _windowRectOf(content);
      expect(
        painted.intersect(drawn),
        drawn,
        reason: '$where region clips ${content.runtimeType} at $drawn',
      );
    }
  }
}

void _expectTopChromeInRegion(ShellLayout layout) {
  _expectInEnabledRegion(
    find.byKey(onboardingProgressKey),
    '$layout progress pill',
  );
  _expectInEnabledRegion(find.byKey(onboardingToggleKey), '$layout toggle');
}

void main() {
  testWidgets(
    'every glass panel of the onboarding frame sits in a small sampling region on both layouts',
    (WidgetTester tester) async {
      for (final ShellLayout layout in ShellLayout.values) {
        await _onLayout(layout, () async {
          final db.AppDatabase database = await _pump(
            tester,
            layout,
            chapter: OnboardingChapter.day,
            home: OnboardingFrame(layout: layout),
          );
          switch (layout) {
            case ShellLayout.bottomBar:
              final Iterable<Element> glass = find
                  .descendant(
                    of: find.byType(OnboardingFrame),
                    matching: find.byType(BackdropFilter),
                  )
                  .evaluate();
              expect(glass, isNotEmpty);
              for (final Element panel in glass) {
                expect(
                  _inEnabledRegion(panel),
                  isTrue,
                  reason: '${panel.widget} sits outside every region',
                );
              }
              expect(_enabledRegions(tester), hasLength(2));
            case ShellLayout.sidebar:
              _expectTopChromeInRegion(layout);
              _expectInEnabledRegion(
                find.byKey(onboardingSkipKey),
                '$layout Skip',
              );
          }
          _expectSmallRegions(tester, layout);
          await _close(tester, database);
        });
      }
    },
  );

  testWidgets(
    'the year controls and the meadow picking controls blur inside small sampling regions on both layouts',
    (WidgetTester tester) async {
      for (final ShellLayout layout in ShellLayout.values) {
        await _onLayout(layout, () async {
          final db.AppDatabase grown = await _pump(
            tester,
            layout,
            chapter: OnboardingChapter.year,
            yearPicking: false,
            home: YearChapter(layout: layout),
          );
          await _untilMeadowReady(tester);
          expect(find.text('A whole year'), findsOneWidget);
          _expectInEnabledRegion(find.byKey(yearSliderKey), '$layout year box');
          _expectInEnabledRegion(find.byKey(yearReplayKey), '$layout replay');
          _expectSmallRegions(tester, layout);
          await _close(tester, grown);

          final db.AppDatabase picking = await _pump(
            tester,
            layout,
            chapter: OnboardingChapter.year,
            home: YearChapter(layout: layout),
          );
          expect(find.byType(MeadowPickingStage), findsOneWidget);
          for (final (Key key, String circle) in <(Key, String)>[
            (meadowPreviousKey, 'previous'),
            (meadowShuffleKey, 'shuffle'),
            (meadowNextKey, 'next'),
            (meadowSkyKey, 'sky'),
          ]) {
            _expectInEnabledRegion(find.byKey(key), '$layout $circle');
          }
          _expectSmallRegions(tester, layout);
          _expectRegionHugsCluster(
            tester,
            find.byKey(meadowPickingControlsKey),
          );
          await _close(tester, picking);
        });
      }
    },
  );

  testWidgets(
    'a cluster holding fewer than two glass panels draws no sampling region',
    (WidgetTester tester) async {
      await _onLayout(ShellLayout.bottomBar, () async {
        final db.AppDatabase database = await _pump(
          tester,
          ShellLayout.bottomBar,
          chapter: OnboardingChapter.opening,
          home: const OnboardingFrame(layout: ShellLayout.bottomBar),
        );
        expect(find.byKey(onboardingBackKey), findsNothing);
        _expectOutsideEnabledRegions(
          find.byType(OnboardingForwardButton),
          'phone forward circle',
        );
        _expectTopChromeInRegion(ShellLayout.bottomBar);
        await _close(tester, database);
      });

      await _onLayout(ShellLayout.sidebar, () async {
        final db.AppDatabase database = await _pump(
          tester,
          ShellLayout.sidebar,
          chapter: OnboardingChapter.day,
          home: const OnboardingFrame(layout: ShellLayout.sidebar),
        );
        _expectOutsideEnabledRegions(
          find.byKey(onboardingBackKey),
          'sidebar back button',
        );
        _expectTopChromeInRegion(ShellLayout.sidebar);
        await _close(tester, database);
      });
    },
  );

  testWidgets(
    'on a landscape phone no drawn sampling region is taller than half the window',
    (WidgetTester tester) async {
      await _onLayout(ShellLayout.bottomBar, () async {
        final db.AppDatabase grown = await _pump(
          tester,
          ShellLayout.bottomBar,
          chapter: OnboardingChapter.year,
          yearPicking: false,
          window: _landscapePhoneWindow,
          home: const YearChapter(layout: ShellLayout.bottomBar),
        );
        await _untilMeadowReady(tester);
        expect(find.text('A whole year'), findsOneWidget);
        _expectNoDrawnRegionTallerThanHalf(tester, _landscapePhoneWindow);
        await _close(tester, grown);

        final db.AppDatabase picking = await _pump(
          tester,
          ShellLayout.bottomBar,
          chapter: OnboardingChapter.year,
          window: _landscapePhoneWindow,
          home: const YearChapter(layout: ShellLayout.bottomBar),
        );
        expect(find.byType(MeadowPickingStage), findsOneWidget);
        _expectNoDrawnRegionTallerThanHalf(tester, _landscapePhoneWindow);
        await _close(tester, picking);

        final db.AppDatabase frame = await _pump(
          tester,
          ShellLayout.bottomBar,
          chapter: OnboardingChapter.day,
          window: _landscapePhoneWindow,
          home: const OnboardingFrame(layout: ShellLayout.bottomBar),
        );
        _expectNoDrawnRegionTallerThanHalf(tester, _landscapePhoneWindow);
        await _close(tester, frame);
      });
    },
  );

  testWidgets(
    'every drawn sampling region hugs the glass and text it holds on every chapter and both layouts',
    (WidgetTester tester) async {
      for (final ShellLayout layout in ShellLayout.values) {
        await _onLayout(layout, () async {
          for (final OnboardingChapter chapter in OnboardingChapter.values) {
            if (chapter == OnboardingChapter.year) {
              continue;
            }
            final db.AppDatabase database = await _pump(
              tester,
              layout,
              chapter: chapter,
              home: OnboardingFrame(layout: layout),
            );
            _expectDrawnRegionsHugWhatTheyHold(tester, '$layout $chapter');
            await _close(tester, database);
          }

          final db.AppDatabase grown = await _pump(
            tester,
            layout,
            chapter: OnboardingChapter.year,
            yearPicking: false,
            home: YearChapter(layout: layout),
          );
          await _untilMeadowReady(tester);
          _expectDrawnRegionsHugWhatTheyHold(tester, '$layout grown year');
          await _close(tester, grown);

          final db.AppDatabase picking = await _pump(
            tester,
            layout,
            chapter: OnboardingChapter.year,
            home: YearChapter(layout: layout),
          );
          _expectDrawnRegionsHugWhatTheyHold(tester, '$layout picking');
          await _close(tester, picking);
        });
      }
    },
  );
}
