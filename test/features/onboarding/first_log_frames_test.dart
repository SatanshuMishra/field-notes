import 'dart:io';
import 'dart:ui' as ui;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/onboarding/chapters/first_log_page.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import '../capture/core/capture_test_support.dart' show FakeNoteWriter;

const String _framesFolder = 'build/ship_1_14';
const String _walk = 'a quiet morning walk';

final DateTime _afternoon = DateTime(2026, 12, 15, 15, 13);

const OnboardingDraft _moodChosen = OnboardingDraft(
  entryDate: '2026-12-15',
  regionWeek: WeekStart.sunday,
  week: WeekStart.sunday,
  planted: true,
  grown: true,
  picked: true,
  mood: Mood.calm,
);

typedef _Shot = ({
  String name,
  ShellLayout layout,
  Size view,
  Brightness brightness,
});

TargetPlatform _platformOf(ShellLayout layout) => switch (layout) {
  ShellLayout.sidebar => TargetPlatform.windows,
  ShellLayout.bottomBar => TargetPlatform.android,
};

Future<void> _rest(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  for (int step = 0; step < 40; step++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _capture(WidgetTester tester, GlobalKey boundary, String name) {
  final RenderRepaintBoundary render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final File target = File('$_framesFolder/$name.png');
  return tester.runAsync(() async {
    final ui.Image image = await render.toImage();
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) {
        throw StateError('Could not encode $name as PNG');
      }
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _render(WidgetTester tester, _Shot shot) async {
  final TargetPlatform platform = _platformOf(shot.layout);
  debugDefaultTargetPlatformOverride = platform;
  try {
    final GlobalKey boundary = GlobalKey();
    await pumpShell(
      tester,
      RepaintBoundary(
        key: boundary,
        child: Material(child: OnboardingFrame(layout: shot.layout)),
      ),
      platform: platform,
      surface: shot.view,
      brightness: shot.brightness,
      overrides: <Override>[
        todayClockProvider.overrideWithValue(() => _afternoon),
        noteWriterProvider.overrideWith((Ref ref) => FakeNoteWriter()),
        onboardingControllerProvider.overrideWithBuild(
          (Ref ref, OnboardingController controller) =>
              const OnboardingFlowRunning(
                chapter: OnboardingChapter.moment,
                draft: _moodChosen,
              ),
        ),
      ],
    );
    await _rest(tester);
    await tester.enterText(find.byKey(momentFieldKey), _walk);
    await _rest(tester);
    await tester.tap(find.byKey(onboardingPrimaryKey));
    await _rest(tester);
    expect(find.byKey(firstLogPageKey), findsOneWidget, reason: shot.name);

    await _capture(tester, boundary, shot.name);
    expect(
      File('$_framesFolder/${shot.name}.png').existsSync(),
      isTrue,
      reason: shot.name,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

void main() {
  testWidgets('renders the first log on desktop in light and dark', (
    WidgetTester tester,
  ) async {
    await _render(tester, (
      name: 'first-log-light',
      layout: ShellLayout.sidebar,
      view: const Size(1200, 760),
      brightness: Brightness.light,
    ));
    await _render(tester, (
      name: 'first-log-dark',
      layout: ShellLayout.sidebar,
      view: const Size(1200, 760),
      brightness: Brightness.dark,
    ));
  });

  testWidgets('renders the first log on a phone and a small window', (
    WidgetTester tester,
  ) async {
    await _render(tester, (
      name: 'first-log-phone',
      layout: ShellLayout.bottomBar,
      view: const Size(384, 832),
      brightness: Brightness.light,
    ));
    await _render(tester, (
      name: 'first-log-smallest',
      layout: ShellLayout.sidebar,
      view: const Size(720, 558),
      brightness: Brightness.light,
    ));
  });
}
