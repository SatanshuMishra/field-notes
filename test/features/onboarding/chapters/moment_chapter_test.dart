import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/flowers/flower_bloom.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/services/note_writer.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../capture/core/capture_test_support.dart'
    show FakeNoteWriter, NoteSaveCall;

const String _kicker = 'a moment';
const String _title = 'Write a little about today.';
const String _placeholder = 'Start writing…';
const String _lineError = 'Couldn’t save this line. Keep typing to try again.';

const Duration _pause = Duration(milliseconds: 600);
const Duration _slowSave = Duration(seconds: 2);
const Duration _focusSettle = Duration(milliseconds: 50);
const int _maxTabs = 10;

final DateTime _openedAt = DateTime(2026, 10, 14, 9, 41);

const OnboardingDraft _draft = OnboardingDraft(
  entryDate: '2026-10-14',
  regionWeek: WeekStart.sunday,
  week: WeekStart.sunday,
  mood: Mood.calm,
);

typedef _Layout = ({
  ShellLayout layout,
  TargetPlatform platform,
  PointerDeviceKind pointer,
  Size surface,
  String date,
});

const _Layout _sidebar = (
  layout: ShellLayout.sidebar,
  platform: TargetPlatform.macOS,
  pointer: PointerDeviceKind.mouse,
  surface: Size(1280, 758),
  date: 'Wednesday, October 14',
);

const _Layout _bottomBar = (
  layout: ShellLayout.bottomBar,
  platform: TargetPlatform.android,
  pointer: PointerDeviceKind.touch,
  surface: Size(360, 740),
  date: 'Wed, Oct 14',
);

const List<_Layout> _layouts = <_Layout>[_sidebar, _bottomBar];

const List<(_Layout, Size)> _smallest = <(_Layout, Size)>[
  (_sidebar, Size(720, 558)),
  (_bottomBar, Size(360, 640)),
];

Future<void> _onLayout(_Layout layout, Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = layout.platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _pumpMoment(
  WidgetTester tester,
  _Layout layout, {
  required NoteWriter writer,
  bool reduceMotion = false,
  Size? surface,
}) async {
  await pumpShell(
    tester,
    Builder(
      builder: (BuildContext context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Material(child: MomentChapter(layout: layout.layout)),
      ),
    ),
    platform: layout.platform,
    surface: surface ?? layout.surface,
    overrides: <Override>[
      todayClockProvider.overrideWithValue(() => _openedAt),
      noteWriterProvider.overrideWith((Ref ref) => writer),
      onboardingControllerProvider.overrideWithBuild(
        (Ref ref, OnboardingController controller) =>
            const OnboardingFlowRunning(
              chapter: OnboardingChapter.moment,
              draft: _draft,
            ),
      ),
    ],
  );
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

Future<void> _flush(WidgetTester tester) async {
  for (int frame = 0; frame < 5; frame++) {
    await tester.pump();
  }
}

Future<void> _run(WidgetTester tester, Duration total) async {
  const Duration step = Duration(milliseconds: 100);
  for (Duration spent = Duration.zero; spent < total; spent += step) {
    await tester.pump(step);
  }
}

void _traditionalHighlight() {
  final FocusHighlightStrategy previous =
      FocusManager.instance.highlightStrategy;
  FocusManager.instance.highlightStrategy =
      FocusHighlightStrategy.alwaysTraditional;
  addTearDown(() => FocusManager.instance.highlightStrategy = previous);
}

Future<void> _settleFocus(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(_focusSettle);
}

OnboardingFlow _flow(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MomentChapter)))
        .read(onboardingControllerProvider);

OnboardingDraft _draftNow(WidgetTester tester) => switch (_flow(tester)) {
  OnboardingFlowRunning(:final OnboardingDraft draft) => draft,
  OnboardingFlowHidden() ||
  OnboardingFlowMap() => throw StateError('onboarding is not running'),
};

Finder get _field => find.descendant(
  of: find.byKey(momentFieldKey),
  matching: find.byType(EditableText),
);

String _fieldText(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller.text;

EditableTextState _editable(WidgetTester tester) =>
    tester.state<EditableTextState>(_field);

Future<void> _tabToField(WidgetTester tester, String route) async {
  for (int press = 0; press < _maxTabs; press++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await _settleFocus(tester);
    if (_editable(tester).widget.focusNode.hasPrimaryFocus) {
      return;
    }
  }
  fail('$route: Tab never focuses the note field');
}

void _expectCaretWithoutRing(WidgetTester tester, String route) {
  final EditableTextState editable = _editable(tester);
  expect(editable.widget.focusNode.hasPrimaryFocus, isTrue, reason: route);
  expect(find.byKey(focusRingKey), findsNothing, reason: route);
  expect(editable.renderEditable.selection?.isCollapsed, isTrue, reason: route);
  expect(editable.renderEditable.showCursor.value, isTrue, reason: route);
  expect(editable.cursorCurrentlyVisible, isTrue, reason: route);
}

void main() {
  testWidgets('the write page shows the heading, the date and an empty field', (
    WidgetTester tester,
  ) async {
    for (final _Layout layout in _layouts) {
      await _onLayout(layout, () async {
        await _pumpMoment(tester, layout, writer: FakeNoteWriter());
        await _run(tester, const Duration(seconds: 1));
        expect(find.text(_kicker), findsOneWidget, reason: '$layout');
        expect(find.text(_title), findsOneWidget, reason: '$layout');
        expect(
          find.descendant(
            of: find.byKey(momentDateKey),
            matching: find.text(layout.date),
          ),
          findsOneWidget,
          reason: '$layout',
        );
        expect(_fieldText(tester), isEmpty);
        expect(find.text(_placeholder), findsOneWidget, reason: '$layout');
        expect(find.byType(FlowerBloom), findsNothing, reason: '$layout');
        expect(find.byKey(momentSaveErrorKey), findsNothing);
        await _unmount(tester);
      });
    }
  });

  testWidgets('a line saves after a pause and a later line saves again', (
    WidgetTester tester,
  ) async {
    for (final _Layout layout in _layouts) {
      await _onLayout(layout, () async {
        final FakeNoteWriter writer = FakeNoteWriter(delay: _slowSave);
        await _pumpMoment(tester, layout, writer: writer);
        await tester.enterText(_field, 'The ferry');
        expect(_draftNow(tester).noteText, 'The ferry');
        await tester.pump(_pause);
        await _flush(tester);
        expect(_draftNow(tester).noteSave, NoteSaveState.saving);

        await tester.pump(_slowSave);
        await _flush(tester);
        expect(_draftNow(tester).noteSave, NoteSaveState.saved);

        await tester.enterText(_field, 'The ferry was late');
        await tester.pump(_pause);
        await _flush(tester);
        await tester.pump(_slowSave);
        await _flush(tester);
        expect(_draftNow(tester).noteSave, NoteSaveState.saved);
        expect(writer.saves.map((NoteSaveCall save) => save.source), <String>[
          'The ferry',
          'The ferry was late',
        ]);
        expect(find.byKey(momentSaveErrorKey), findsNothing);
        await _unmount(tester);
      });
    }
  });

  testWidgets('a failed save shows the line error in the danger ink', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    for (final _Layout layout in _layouts) {
      await _onLayout(layout, () async {
        final FakeNoteWriter writer = FakeNoteWriter(
          failure: const NoteWriteException('disk full'),
        );
        await _pumpMoment(tester, layout, writer: writer);
        await tester.enterText(_field, 'The ferry was late');
        await tester.pump(_pause);
        await _flush(tester);
        expect(_draftNow(tester).noteSave, NoteSaveState.failed);
        final Finder error = find.byKey(momentSaveErrorKey);
        expect(error, findsOneWidget);
        expect(tester.widget<Text>(error).data, _lineError);
        expect(
          tester.widget<Text>(error).style?.color,
          FieldNotesColors.light.dangerInk,
        );
        expect(
          tester.getSemantics(error),
          isSemantics(isLiveRegion: true, label: _lineError),
        );
        expect(
          tester.getRect(error).top,
          greaterThanOrEqualTo(
            tester.getRect(find.byKey(momentFieldKey)).bottom,
          ),
        );
        expect(_fieldText(tester), 'The ferry was late');
        await _unmount(tester);
      });
    }
    semantics.dispose();
  });

  testWidgets('the field keeps a line to type in on the smallest windows', (
    WidgetTester tester,
  ) async {
    for (final (_Layout layout, Size surface) in _smallest) {
      await _onLayout(layout, () async {
        await _pumpMoment(
          tester,
          layout,
          writer: FakeNoteWriter(),
          surface: surface,
        );
        await _run(tester, const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: '$surface');
        final Rect field = tester.getRect(find.byKey(momentFieldKey));
        expect(field.height, greaterThanOrEqualTo(24), reason: '$surface');
        expect(field.bottom, lessThanOrEqualTo(surface.height));
        expect(find.text(_title), findsOneWidget, reason: '$surface');
        await _unmount(tester);
      });
    }
  });

  testWidgets('the note field shows no outline when it has focus', (
    WidgetTester tester,
  ) async {
    _traditionalHighlight();
    for (final _Layout layout in _layouts) {
      await _onLayout(layout, () async {
        final String pressed = '${layout.layout} by ${layout.pointer.name}';
        await _pumpMoment(tester, layout, writer: FakeNoteWriter());
        await _run(tester, const Duration(seconds: 1));
        await tester.tap(_field, kind: layout.pointer);
        await _settleFocus(tester);
        _expectCaretWithoutRing(tester, pressed);
        await _unmount(tester);

        final String tabbed = '${layout.layout} by Tab';
        await _pumpMoment(tester, layout, writer: FakeNoteWriter());
        await _run(tester, const Duration(seconds: 1));
        FocusManager.instance.primaryFocus?.unfocus();
        await _settleFocus(tester);
        await _tabToField(tester, tabbed);
        _expectCaretWithoutRing(tester, tabbed);
        await _unmount(tester);
      });
    }
  });

  testWidgets('the page rises in unless animations are disabled', (
    WidgetTester tester,
  ) async {
    for (final _Layout layout in _layouts) {
      await _onLayout(layout, () async {
        Opacity heading() => tester.widget<Opacity>(
          find
              .ancestor(of: find.text(_title), matching: find.byType(Opacity))
              .first,
        );
        await _pumpMoment(tester, layout, writer: FakeNoteWriter());
        expect(heading().opacity, lessThan(1), reason: '$layout');
        await _run(tester, const Duration(seconds: 1));
        expect(heading().opacity, 1, reason: '$layout');
        await _unmount(tester);

        await _pumpMoment(
          tester,
          layout,
          writer: FakeNoteWriter(),
          reduceMotion: true,
        );
        expect(heading().opacity, 1, reason: '$layout');
        expect(
          tester
              .widget<Opacity>(
                find
                    .ancestor(
                      of: find.byKey(momentFieldKey),
                      matching: find.byType(Opacity),
                    )
                    .first,
              )
              .opacity,
          1,
          reason: '$layout',
        );
        await _unmount(tester);
      });
    }
  });
}
