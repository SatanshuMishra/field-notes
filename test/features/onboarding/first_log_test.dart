import 'dart:ui' as ui;

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/flowers/flower_bloom.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/widgets/sticker_card.dart';
import 'package:field_notes/domain/mood/mood.dart';
import 'package:field_notes/domain/settings/week_start.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/entry_cards/compact/compact_log_card.dart';
import 'package:field_notes/features/entry_cards/compact/log_actions_pill.dart';
import 'package:field_notes/features/note_engine/reader/note_reader_view.dart'
    show NoteReaderView;
import 'package:field_notes/features/onboarding/chapters/first_log_page.dart';
import 'package:field_notes/features/onboarding/chapters/garden_scene.dart';
import 'package:field_notes/features/onboarding/chapters/moment_chapter.dart';
import 'package:field_notes/features/onboarding/onboarding.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import '../capture/core/capture_test_support.dart' show FakeNoteWriter;

const String _walk = 'a quiet morning walk';
const String _title = 'My first field note';
const String _heading = 'Your first log.';
const String _moreWays = 'And there’s more than one way to keep a memory.';
const String _foot = 'You’ll find both on Today, once you’re set up.';
const String _stamp = '3:13 PM · afternoon';
const String _chip = 'NOTE';
const String _voiceSign = 'your voice';
const String _videoSign = 'a video';
const Key _rawPhotos = ValueKey<String>('moment-photos');
const List<double> _cardTilts = <double>[-0.5, 0.4];
const int _tabStops = 12;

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

Future<void> _rest(WidgetTester tester) async {
  for (int frame = 0; frame < 4; frame++) {
    await tester.pump();
  }
  for (int step = 0; step < 35; step++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpWritten(WidgetTester tester, _Page page) async {
  await pumpShell(
    tester,
    Material(child: OnboardingFrame(layout: page.layout)),
    platform: page.platform,
    surface: page.surface,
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
}

Future<void> _keepThis(WidgetTester tester) async {
  await tester.tap(find.byKey(onboardingPrimaryKey));
  await _rest(tester);
}

Future<void> _unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 1));
}

OnboardingFlowRunning _flow(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(OnboardingFrame)))
            .read(onboardingControllerProvider)
        as OnboardingFlowRunning;

Finder get _card => find.byKey(firstLogCardKey);

Finder _inCard(Finder matching) =>
    find.descendant(of: _card, matching: matching);

String _noteRead(WidgetTester tester) =>
    tester.widget<NoteReaderView>(_inCard(find.byType(NoteReaderView))).source;

bool _focusInCard(WidgetTester tester) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  final Element card = tester.element(_card);
  bool inside = identical(focused, card);
  focused.visitAncestorElements((Element ancestor) {
    inside = inside || identical(ancestor, card);
    return !inside;
  });
  return inside;
}

const double _soilLuminanceAtMost = 0.6;

typedef _Snapshot = ({ByteData pixels, int width, RenderRepaintBoundary area});

Future<_Snapshot> _snapshot(WidgetTester tester) async {
  RenderObject? node = tester.renderObject(find.byType(OnboardingFrame));
  while (node is! RenderRepaintBoundary) {
    node = node!.parent;
  }
  final RenderRepaintBoundary area = node;
  final (ByteData, int)? captured = await tester.runAsync(() async {
    final ui.Image image = await area.toImage();
    final ByteData? bytes = await image.toByteData();
    final int width = image.width;
    image.dispose();
    return (bytes!, width);
  });
  return (pixels: captured!.$1, width: captured.$2, area: area);
}

bool _soilAt(_Snapshot snapshot, Offset global) {
  final Offset local = snapshot.area.globalToLocal(global);
  final int at = (local.dy.floor() * snapshot.width + local.dx.floor()) * 4;
  final Color pixel = Color.fromARGB(
    255,
    snapshot.pixels.getUint8(at),
    snapshot.pixels.getUint8(at + 1),
    snapshot.pixels.getUint8(at + 2),
  );
  return pixel.computeLuminance() <= _soilLuminanceAtMost;
}

Offset _beside(WidgetTester tester, LogDrawingKind kind, double sceneMiddle) {
  final Rect drawing = tester.getRect(find.byKey(gardenLogFlowerKey(kind)));
  final LogDrawingArt art = logDrawingArt(kind, LogDrawingCut.planted);
  final Offset foot =
      art.foot ?? Offset(art.viewBox.width / 2, art.viewBox.height);
  final Offset base =
      drawing.topLeft + foot * (drawing.height / art.viewBox.height);
  final double holeHalf = drawing.height * 0.11;
  final double inward = base.dx < sceneMiddle ? 1 : -1;
  return Offset(base.dx + inward * (holeHalf + 3), base.dy - 2);
}

void main() {
  testWidgets('the voice and video flowers grow from the soil under them', (
    WidgetTester tester,
  ) async {
    for (final _Page page in <_Page>[_desktop, _phone]) {
      await _on(page, () async {
        await _pumpWritten(tester, page);
        await _keepThis(tester);
        final _Snapshot snapshot = await _snapshot(tester);
        final double middle = page.surface.width / 2;
        for (final LogDrawingKind kind in <LogDrawingKind>[
          LogDrawingKind.voice,
          LogDrawingKind.video,
        ]) {
          expect(
            _soilAt(snapshot, _beside(tester, kind, middle)),
            isTrue,
            reason: '${page.layout.name} ${kind.name} base sits above the soil',
          );
        }
        await _unmount(tester);
      });
    }
  });

  testWidgets('Keep this opens the first log on desktop and phone', (
    WidgetTester tester,
  ) async {
    for (final _Page page in <_Page>[_desktop, _phone]) {
      await _on(page, () async {
        await _pumpWritten(tester, page);
        await _keepThis(tester);

        expect(find.byKey(firstLogPageKey), findsOneWidget, reason: '$page');
        expect(find.text(_heading), findsOneWidget, reason: '$page');
        expect(find.text(_moreWays), findsOneWidget, reason: '$page');
        expect(_flow(tester).draft.showingFirstLog, isTrue);
        await _unmount(tester);
      });
    }
  });

  testWidgets('the first log shows the note as a Today card', (
    WidgetTester tester,
  ) async {
    await _on(_desktop, () async {
      await _pumpWritten(tester, _desktop);
      await _keepThis(tester);

      expect(_inCard(find.byType(CompactLogCard)), findsOneWidget);
      expect(_noteRead(tester), _walk);
      expect(_inCard(find.text(_stamp)), findsOneWidget);
      expect(_inCard(find.text(_chip)), findsOneWidget);
      expect(_inCard(find.text(_title)), findsOneWidget);
      expect(_inCard(find.byType(FlowerBloom)), findsNothing);
      final StickerCard sticker = tester.widget<StickerCard>(
        _inCard(find.byType(StickerCard)),
      );
      expect(_cardTilts, contains(sticker.rotationDegrees));

      await tester.tap(_card, warnIfMissed: false);
      await _rest(tester);
      expect(
        Navigator.of(tester.element(find.byKey(firstLogPageKey))).canPop(),
        isFalse,
      );
      expect(_flow(tester).chapter, OnboardingChapter.moment);
      expect(_flow(tester).draft.showingFirstLog, isTrue);
      expect(_flow(tester).draft.noteText, _walk);
      expect(_noteRead(tester), _walk);

      for (int stop = 0; stop < _tabStops; stop++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_focusInCard(tester), isFalse, reason: 'Tab stop $stop');
      }
      expect(
        tester.getSemantics(_card),
        matchesSemantics(
          label: '$_title\n$_walk',
          isButton: false,
          hasTapAction: false,
        ),
      );
      await _unmount(tester);
    });
  });

  testWidgets('the Today card on the first log leaves its top right clear', (
    WidgetTester tester,
  ) async {
    for (final _Page page in <_Page>[_desktop, _phone]) {
      await _on(page, () async {
        await _pumpWritten(tester, page);
        await _keepThis(tester);

        expect(_inCard(find.byType(CompactLogCard)), findsOneWidget);
        expect(_inCard(find.byType(LogCardActions)), findsNothing);
        expect(_inCard(find.byKey(logActionsOpenKey)), findsNothing);
        expect(_inCard(find.byKey(logActionsMoreKey)), findsNothing);
        await _unmount(tester);
      });
    }
  });

  testWidgets('the note on the first log starts under the stamp as on Today', (
    WidgetTester tester,
  ) async {
    for (final _Page page in <_Page>[_desktop, _phone]) {
      await _on(page, () async {
        await _pumpWritten(tester, page);
        await _keepThis(tester);

        final Rect stamp = tester.getRect(_inCard(find.text(_stamp)));
        final Rect column = tester.getRect(
          find
              .descendant(
                of: _inCard(find.byType(NoteReaderView)),
                matching: find.byType(SizedBox),
              )
              .first,
        );
        final Rect reader = tester.getRect(
          _inCard(find.byType(NoteReaderView)),
        );
        expect(column.left, closeTo(stamp.left, 1), reason: '$page');
        expect(column.width, closeTo(reader.width, 0.5), reason: '$page');
        await _unmount(tester);
      });
    }
  });

  testWidgets('only the voice and video flowers grow with their signs', (
    WidgetTester tester,
  ) async {
    await _on(_desktop, () async {
      await _pumpWritten(tester, _desktop);
      await _keepThis(tester);

      expect(find.text(_voiceSign), findsOneWidget);
      expect(find.text(_videoSign), findsOneWidget);
      for (final LogDrawingKind kind in <LogDrawingKind>[
        LogDrawingKind.voice,
        LogDrawingKind.video,
      ]) {
        final LogDrawing drawing = tester.widget<LogDrawing>(
          find.byKey(gardenLogFlowerKey(kind)),
        );
        expect(drawing.kind, kind);
        expect(drawing.cut, LogDrawingCut.planted);
      }
      expect(find.byType(LogDrawing), findsNWidgets(2));
      expect(find.byKey(gardenFlowerKey(Mood.calm.flower)), findsNothing);
      expect(find.byKey(_rawPhotos), findsNothing);
      expect(find.text(_foot), findsOneWidget);
      await _unmount(tester);
    });
  });

  testWidgets('Next leaves the first log and Back returns with the words', (
    WidgetTester tester,
  ) async {
    await _on(_desktop, () async {
      await _pumpWritten(tester, _desktop);
      await _keepThis(tester);

      await tester.tap(find.byKey(onboardingBackKey));
      await _rest(tester);
      expect(find.byKey(firstLogPageKey), findsNothing);
      expect(find.byKey(momentFieldKey), findsOneWidget);
      expect(find.text(_walk), findsOneWidget);
      expect(_flow(tester).chapter, OnboardingChapter.moment);

      await _keepThis(tester);
      expect(find.byKey(firstLogPageKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(onboardingPrimaryKey),
          matching: find.text(onboardingNextLabel),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(onboardingPrimaryKey));
      await _rest(tester);
      expect(_flow(tester).chapter, OnboardingChapter.month);
      expect(find.byKey(firstLogPageKey), findsNothing);
      await _unmount(tester);
    });
  });
}
