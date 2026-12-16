import 'package:field_notes/design/icons/capture_icons.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/chooser/capture_chooser_sheet.dart';
import 'package:field_notes/features/capture/core/capture.dart';
import 'package:field_notes/features/today/today_capture_buttons.dart';
import 'package:field_notes/features/today/today_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../today/support/today_harness.dart';
import '../core/capture_test_support.dart';

const String _oldSubtitle = 'how do you want to plant today?';
const String _unavailable = 'Coming soon';
const Size _narrowWindow = Size(1000, 760);

const Map<EntryType, LogDrawingKind> _kindFor = <EntryType, LogDrawingKind>{
  EntryType.text: LogDrawingKind.note,
  EntryType.voice: LogDrawingKind.voice,
  EntryType.video: LogDrawingKind.video,
};

LogDrawingCut _smallCutFor(EntryType type) =>
    type == EntryType.text ? LogDrawingCut.smallOnRose : LogDrawingCut.small;

CaptureRouteRegistry _everyRoute() => EntryType.values.fold(
  CaptureRouteRegistry.empty,
  (CaptureRouteRegistry registry, EntryType type) => registry.withRoute(
    CaptureRoute(
      type: type,
      open: (BuildContext context, String date) async => null,
    ),
  ),
);

LogDrawing _onlyDrawingIn(WidgetTester tester, Finder owner) {
  final Finder drawings = find.descendant(
    of: owner,
    matching: find.byType(LogDrawing),
  );
  expect(drawings, findsOneWidget);
  return tester.widget<LogDrawing>(drawings);
}

void _expectNoRouteDescriptions() {
  for (final CaptureOption option in captureOptions) {
    expect(find.text(option.description), findsNothing);
  }
}

Future<void> _pumpPhoneSheet(
  WidgetTester tester,
  Set<EntryType> availableTypes,
  List<EntryType> selected,
) => tester.pumpWidget(
  captureHarness(
    CaptureChooserSheet(
      availableTypes: availableTypes,
      onOptionSelected: selected.add,
      layout: ShellLayout.bottomBar,
    ),
  ),
);

void main() {
  testWidgets('each Today row shows its drawing and label with no caption', (
    WidgetTester tester,
  ) async {
    await pumpToday(
      tester,
      const TodayCaptureButtons(date: '2026-12-15'),
      overrides: <Override>[
        captureRoutesProvider.overrideWithValue(_everyRoute()),
      ],
    );

    expect(find.byType(StickerButton), findsNWidgets(3));
    for (final CaptureOption option in captureOptions) {
      final Finder row = find.widgetWithText(StickerButton, option.label);
      expect(row, findsOneWidget);
      final LogDrawing drawing = _onlyDrawingIn(tester, row);
      expect(drawing.kind, _kindFor[option.type]);
      expect(drawing.cut, _smallCutFor(option.type));
    }
    expect(find.byType(CaptureIcon), findsNothing);
    _expectNoRouteDescriptions();
  });

  testWidgets(
    'the phone sheet shows Capture a moment with rows like the desktop and no '
    'subtitle or captions',
    (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      await _pumpPhoneSheet(tester, EntryType.values.toSet(), <EntryType>[]);

      expect(find.text('Capture a moment'), findsOneWidget);
      expect(find.text(_oldSubtitle), findsNothing);
      _expectNoRouteDescriptions();
      for (final CaptureOption option in captureOptions) {
        final Finder row = find.byKey(captureChooserRowKey(option.type));
        final LogDrawing drawing = _onlyDrawingIn(tester, row);
        expect(drawing.kind, _kindFor[option.type]);
        expect(drawing.cut, _smallCutFor(option.type));
        expect(
          find.descendant(of: row, matching: find.text(option.label)),
          findsOneWidget,
        );
        expect(tester.getSemantics(row).label, option.label);
      }
      semantics.dispose();
    },
  );

  testWidgets('an unavailable row keeps its reason', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    final List<EntryType> selected = <EntryType>[];
    await _pumpPhoneSheet(tester, const <EntryType>{
      EntryType.text,
      EntryType.voice,
    }, selected);

    final Finder videoRow = find.byKey(captureChooserRowKey(EntryType.video));
    expect(tester.widget<Pressable>(videoRow).enabled, isFalse);
    final Finder label = find.descendant(
      of: videoRow,
      matching: find.text('Record video'),
    );
    final Finder reason = find.descendant(
      of: videoRow,
      matching: find.text(_unavailable),
    );
    expect(reason, findsOneWidget);
    expect(
      tester.getRect(reason).top,
      greaterThanOrEqualTo(tester.getRect(label).bottom),
    );
    expect(tester.getSemantics(videoRow).label, 'Record video\n$_unavailable');

    await tester.tap(label);
    await tester.pump();
    expect(selected, isEmpty);

    for (final EntryType type in <EntryType>[EntryType.text, EntryType.voice]) {
      final Finder row = find.byKey(captureChooserRowKey(type));
      expect(
        find.descendant(of: row, matching: find.text(_unavailable)),
        findsNothing,
      );
    }
    expect(find.text(_unavailable), findsOneWidget);
    _expectNoRouteDescriptions();
    semantics.dispose();
  });

  testWidgets(
    'the narrow panel shows the large drawings with handwritten labels and '
    'nothing else',
    (WidgetTester tester) async {
      tester.view.physicalSize = _narrowWindow;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      expect(
        resolveTodayLayout(
          TargetPlatform.windows,
          windowWidth: _narrowWindow.width,
        ),
        TodayLayout.narrowDesktop,
      );
      final List<EntryType> selected = <EntryType>[];
      await tester.pumpWidget(
        captureHarness(
          CaptureChooserSheet(
            availableTypes: EntryType.values.toSet(),
            onOptionSelected: selected.add,
          ),
        ),
      );

      final Finder card = find.byType(StickerCard);
      expect(card, findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text('Capture a moment')),
        findsOneWidget,
      );
      expect(find.text(_oldSubtitle), findsNothing);
      _expectNoRouteDescriptions();

      final List<LogDrawing> drawings = tester
          .widgetList<LogDrawing>(
            find.descendant(of: card, matching: find.byType(LogDrawing)),
          )
          .toList();
      expect(
        drawings.map((LogDrawing drawing) => drawing.kind),
        <LogDrawingKind>[
          LogDrawingKind.note,
          LogDrawingKind.voice,
          LogDrawingKind.video,
        ],
      );
      expect(
        drawings.map((LogDrawing drawing) => drawing.cut).toSet(),
        <LogDrawingCut>{LogDrawingCut.large},
      );

      for (final CaptureOption option in captureOptions) {
        final Text label = tester.widget<Text>(
          find.descendant(of: card, matching: find.text(option.label)),
        );
        expect(label.style?.fontFamily, TypographyTokens.accent);
      }

      final Iterable<CustomPaint> strayPaint = tester
          .widgetList<CustomPaint>(
            find.descendant(of: card, matching: find.byType(CustomPaint)),
          )
          .where((CustomPaint paint) => paint.painter != null);
      final int drawingPaints = find
          .descendant(
            of: find.byType(LogDrawing),
            matching: find.byType(CustomPaint),
          )
          .evaluate()
          .length;
      final int tapePaints = find
          .descendant(
            of: find.byKey(captureChooserTapeKey),
            matching: find.byType(CustomPaint),
          )
          .evaluate()
          .length;
      expect(strayPaint.length, drawingPaints + tapePaints);

      for (final CaptureOption option in captureOptions) {
        await tester.tap(find.text(option.label));
        await tester.pump();
      }
      expect(selected, <EntryType>[
        EntryType.text,
        EntryType.voice,
        EntryType.video,
      ]);
    },
  );
}
