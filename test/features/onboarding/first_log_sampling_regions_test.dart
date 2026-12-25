import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/database/app_database.dart' as db;
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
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

Future<db.AppDatabase> _pumpFirstLog(
  WidgetTester tester,
  ShellLayout layout,
) async {
  tester.view.physicalSize = _windowOf(layout);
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
            chapter: OnboardingChapter.moment,
            draft: const OnboardingDraft(
              entryDate: '2026-06-10',
              regionWeek: WeekStart.sunday,
              week: WeekStart.sunday,
              noteText: 'A first line',
              showingFirstLog: true,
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
        home: Material(child: OnboardingFrame(layout: layout)),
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

List<RenderGlassSamplingRegion> _enabledRegions(WidgetTester tester) => tester
    .renderObjectList<RenderGlassSamplingRegion>(
      find.byType(GlassSamplingRegion),
    )
    .where((RenderGlassSamplingRegion region) => region.enabled)
    .toList();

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

void main() {
  testWidgets(
    'every drawn sampling region on the first log page hugs the glass and text it holds on both layouts',
    (WidgetTester tester) async {
      for (final ShellLayout layout in ShellLayout.values) {
        await _onLayout(layout, () async {
          final db.AppDatabase firstLog = await _pumpFirstLog(tester, layout);
          _expectDrawnRegionsHugWhatTheyHold(tester, '$layout first log');
          await _close(tester, firstLog);
        });
      }
    },
  );
}
