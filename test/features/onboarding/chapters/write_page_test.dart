import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/onboarding/chapters/garden_scene.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../capture/core/capture_test_support.dart'
    show FakeNoteWriter, NoteSaveCall;

const String _placeholder = 'Start writing…';
const String _walk = 'a quiet morning walk';
const Key _rawCard = ValueKey<String>('moment-card');
const Key _rawPhotos = ValueKey<String>('moment-photos');
const Key _rawMedia = ValueKey<String>('moment-media');

const Duration _pause = Duration(milliseconds: 600);
const double _still = 0.5;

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

typedef _Page = ({ShellLayout layout, TargetPlatform platform, Size surface});

const _Page _desktop = (
  layout: ShellLayout.sidebar,
  platform: TargetPlatform.macOS,
  surface: Size(1200, 760),
);

const _Page _phone = (
  layout: ShellLayout.bottomBar,
  platform: TargetPlatform.android,
  surface: Size(384, 832),
);

Future<void> _on(_Page page, Future<void> Function() body) async {
  debugDefaultTargetPlatformOverride = page.platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Future<void> _pumpWritePage(
  WidgetTester tester,
  _Page page, {
  required FakeNoteWriter writer,
}) async {
  await pumpShell(
    tester,
    Material(child: OnboardingFrame(layout: page.layout)),
    platform: page.platform,
    surface: page.surface,
    overrides: <Override>[
      todayClockProvider.overrideWithValue(() => _openedAt),
      noteWriterProvider.overrideWith((Ref ref) => writer),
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
}

Future<void> _rest(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  for (int step = 0; step < 20; step++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

Finder get _field => find.byKey(momentFieldKey);

EditableText _editable(WidgetTester tester) => tester.widget<EditableText>(
  find.descendant(of: _field, matching: find.byType(EditableText)),
);

Pressable _keepThis(WidgetTester tester) => tester.widget<Pressable>(
  find.byWidgetPredicate(
    (Widget widget) =>
        widget is Pressable && widget.key == onboardingPrimaryKey,
  ),
);

Finder _wordsReading(String label) => find.descendant(
  of: find.byKey(onboardingWordCountKey),
  matching: find.text(label),
  matchRoot: true,
);

Rect _gardenRoots(WidgetTester tester) =>
    tester.getRect(find.byKey(gardenRootsKey(Mood.calm.flower)));

String _lines(int count) =>
    <String>[for (int line = 1; line <= count; line++) 'line $line of the day']
        .join('\n');

Future<void> _enter(WidgetTester tester, String text) async {
  await tester.enterText(_field, text);
  await _rest(tester);
}

void _expectOnScreen(WidgetTester tester, Finder finder, String reason) {
  final Rect rect = tester.getRect(finder);
  final Size view = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(rect.top, greaterThanOrEqualTo(0), reason: reason);
  expect(rect.bottom, lessThanOrEqualTo(view.height), reason: reason);
}

void main() {
  testWidgets('the moment field keeps every character past 280', (
    WidgetTester tester,
  ) async {
    await _on(_desktop, () async {
      final FakeNoteWriter writer = FakeNoteWriter();
      await _pumpWritePage(tester, _desktop, writer: writer);
      final String long = List<String>.filled(600, 'a').join();

      await tester.enterText(_field, long);
      await tester.pump(_pause);
      await _rest(tester);

      expect(_editable(tester).controller.text, long);
      expect(_editable(tester).controller.text, hasLength(600));
      expect(writer.saves, isNotEmpty);
      expect(writer.saves.map((NoteSaveCall save) => save.source).last, long);
      await _unmount(tester);
    });
  });

  testWidgets(
    'the field is focused on arrival with Start writing as its placeholder',
    (WidgetTester tester) async {
      await _on(_desktop, () async {
        await _pumpWritePage(tester, _desktop, writer: FakeNoteWriter());

        expect(_editable(tester).focusNode.hasFocus, isTrue);
        expect(
          tester.widget<TextField>(_field).decoration?.hintText,
          _placeholder,
        );
        expect(find.text(_placeholder), findsOneWidget);
        expect(find.byKey(_rawCard), findsNothing);
        await _unmount(tester);
      });
    },
  );

  testWidgets(
    'Keep this is disabled until there is text and counts the words',
    (WidgetTester tester) async {
      await _on(_desktop, () async {
        await _pumpWritePage(tester, _desktop, writer: FakeNoteWriter());

        expect(
          find.descendant(
            of: find.byKey(onboardingPrimaryKey),
            matching: find.text(onboardingKeepThisLabel),
          ),
          findsOneWidget,
        );
        expect(_keepThis(tester).enabled, isFalse);

        await _enter(tester, _walk);

        expect(_keepThis(tester).enabled, isTrue);
        expect(_wordsReading('4 words'), findsOneWidget);
        await _unmount(tester);
      });
    },
  );

  testWidgets('Keep this enables at the first word and never on blank space', (
    WidgetTester tester,
  ) async {
    for (final _Page page in <_Page>[_desktop, _phone]) {
      await _on(page, () async {
        await _pumpWritePage(tester, page, writer: FakeNoteWriter());

        await _enter(tester, '   \n ');
        expect(_keepThis(tester).enabled, isFalse, reason: '$page blank');
        expect(_wordsReading('0 words'), findsOneWidget, reason: '$page');

        await _enter(tester, ' a ');
        expect(_keepThis(tester).enabled, isTrue, reason: '$page one letter');
        expect(_wordsReading('1 word'), findsOneWidget, reason: '$page');
        await _unmount(tester);
      });
    }
  });

  testWidgets('Back keeps the words', (WidgetTester tester) async {
    await _on(_desktop, () async {
      await _pumpWritePage(tester, _desktop, writer: FakeNoteWriter());
      await _enter(tester, _walk);

      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      expect(_field, findsNothing);

      await tester.tap(find.byKey(onboardingPrimaryKey));
      await _rest(tester);

      expect(_field, findsOneWidget);
      expect(_editable(tester).controller.text, _walk);
      expect(find.text(_walk), findsOneWidget);
      await _unmount(tester);
    });
  });

  testWidgets(
    'long text steps the garden back and then scrolls under the date',
    (WidgetTester tester) async {
      await _on(_desktop, () async {
        await _pumpWritePage(tester, _desktop, writer: FakeNoteWriter());
        final Rect rest = _gardenRoots(tester);
        await _enter(tester, _lines(3));
        final Rect short = _gardenRoots(tester);
        expect(short.top, closeTo(rest.top, _still));
        expect(short.width, closeTo(rest.width, _still));

        await _enter(tester, _lines(12));
        final Rect stepped = _gardenRoots(tester);
        expect(
          stepped.top > rest.top + _still ||
              stepped.width < rest.width - _still,
          isTrue,
          reason: 'the garden steps back from $rest, now $stepped',
        );
        _expectOnScreen(tester, find.byKey(momentDateKey), 'date at 12 lines');

        await _enter(tester, _lines(40));
        final Finder scrollable = find.descendant(
          of: _field,
          matching: find.byType(Scrollable),
        );
        final ScrollableState scroll = tester.state<ScrollableState>(
          scrollable.first,
        );
        expect(scroll.position.pixels, greaterThan(0));

        final Rect viewport = tester.getRect(scrollable.first);
        final EditableTextState editable = tester.state<EditableTextState>(
          find.descendant(of: _field, matching: find.byType(EditableText)),
        );
        final RenderEditable render = editable.renderEditable;
        final Rect caret = MatrixUtils.transformRect(
          render.getTransformTo(null),
          render.getLocalRectForCaret(
            TextPosition(offset: editable.textEditingValue.text.length),
          ),
        );
        expect(viewport.inflate(1).contains(caret.center), isTrue);

        final Rect date = tester.getRect(find.byKey(momentDateKey));
        _expectOnScreen(tester, find.byKey(momentDateKey), 'date at 40 lines');
        expect(date.bottom, lessThanOrEqualTo(viewport.top + 1));
        await _unmount(tester);
      });
    },
  );

  testWidgets('the phone write page has the same field and Keep this', (
    WidgetTester tester,
  ) async {
    await _on(_phone, () async {
      await _pumpWritePage(tester, _phone, writer: FakeNoteWriter());

      expect(_editable(tester).focusNode.hasFocus, isTrue);
      expect(find.text(_placeholder), findsOneWidget);
      expect(_keepThis(tester).enabled, isFalse);
      expect(find.byKey(_rawPhotos), findsNothing);
      expect(find.byKey(_rawMedia), findsNothing);

      await _enter(tester, _walk);

      expect(_keepThis(tester).enabled, isTrue);
      expect(_wordsReading('4 words'), findsOneWidget);
      await _unmount(tester);
    });
  });
}
