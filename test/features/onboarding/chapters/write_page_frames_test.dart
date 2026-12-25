import 'dart:io';
import 'dart:ui' as ui;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../capture/core/capture_test_support.dart' show FakeNoteWriter;

const String _framesFolder = 'build/ship_1_14';
const Color _systemKeyboard = Color(0xFFE6E2DC);

const String _longer =
    "I'm realizing life is meant to be lived. It's not meant to be "
    'perfected.\n\n'
    'We took the long way home after dinner and the whole street smelled of '
    'rain. Maya told me about the new job, then about the one she almost '
    'took, and I noticed how much I had missed this. The slow talking. Not '
    'checking anything.\n\n'
    'I want more evenings like it.';

const String _muchLonger =
    '$_longer\n\n'
    'The café on the corner had the window open, and someone inside was '
    'practising the same four bars on a piano, over and over, and none of us '
    'minded it.\n\n'
    'Things I want to keep from today: the yellow window above the bakery, '
    'the dog that sat down in the crossing and would not be moved, and the '
    'way she laughed at it until she had to hold on to the railing.\n\n'
    'Tomorrow I will call Dad. I will walk to work if it is dry. I will try '
    'not to turn this into a list.';

final DateTime _openedAt = DateTime(2026, 12, 15, 9, 41);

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
  String text,
  double keyboard,
});

_Shot _desktop(
  String name, {
  required String text,
  Size view = const Size(1200, 760),
  Brightness brightness = Brightness.light,
}) => (
  name: name,
  layout: ShellLayout.sidebar,
  view: view,
  brightness: brightness,
  text: text,
  keyboard: 0,
);

_Shot _phone(
  String name, {
  required String text,
  required Size view,
  required double keyboard,
}) => (
  name: name,
  layout: ShellLayout.bottomBar,
  view: view,
  brightness: Brightness.light,
  text: text,
  keyboard: keyboard,
);

TargetPlatform _platformOf(ShellLayout layout) => switch (layout) {
  ShellLayout.sidebar => TargetPlatform.windows,
  ShellLayout.bottomBar => TargetPlatform.android,
};

Future<void> _rest(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  for (int step = 0; step < 30; step++) {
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
    tester.view.viewInsets = FakeViewPadding(bottom: shot.keyboard);
    await pumpShell(
      tester,
      RepaintBoundary(
        key: boundary,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Material(child: OnboardingFrame(layout: shot.layout)),
            if (shot.keyboard > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: shot.keyboard,
                child: const ColoredBox(color: _systemKeyboard),
              ),
          ],
        ),
      ),
      platform: platform,
      surface: shot.view,
      brightness: shot.brightness,
      overrides: <Override>[
        todayClockProvider.overrideWithValue(() => _openedAt),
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
    if (shot.text.isNotEmpty) {
      await tester.enterText(find.byKey(momentFieldKey), shot.text);
      await _rest(tester);
    }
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
  testWidgets('renders the empty write page on desktop', (
    WidgetTester tester,
  ) async {
    await _render(tester, _desktop('write-empty', text: ''));
  });

  testWidgets('renders longer and much longer text', (
    WidgetTester tester,
  ) async {
    await _render(tester, _desktop('write-longer', text: _longer));
    await _render(tester, _desktop('write-much', text: _muchLonger));
    await _render(
      tester,
      _desktop(
        'write-much-dark',
        text: _muchLonger,
        brightness: Brightness.dark,
      ),
    );
  });

  testWidgets('renders the small and short-wide windows', (
    WidgetTester tester,
  ) async {
    await _render(
      tester,
      _desktop('write-smallest', text: _muchLonger, view: const Size(720, 558)),
    );
    await _render(
      tester,
      _desktop('write-wide', text: _muchLonger, view: const Size(1440, 578)),
    );
  });

  testWidgets('renders the phone write page', (WidgetTester tester) async {
    await _render(
      tester,
      _phone(
        'phone-write',
        text: '',
        view: const Size(384, 832),
        keyboard: 274,
      ),
    );
    await _render(
      tester,
      _phone(
        'phone-typing',
        text: _muchLonger,
        view: const Size(384, 832),
        keyboard: 274,
      ),
    );
    await _render(
      tester,
      _phone(
        'phone-small',
        text: _muchLonger,
        view: const Size(360, 640),
        keyboard: 262,
      ),
    );
  });
}
