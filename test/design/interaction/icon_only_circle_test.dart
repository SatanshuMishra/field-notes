import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/features/capture/core/capture_day_line.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/log_viewer/log_viewer_panel.dart'
    show logViewerCloseLabel;
import 'package:field_notes/features/log_viewer/viewer_chrome.dart';
import 'package:field_notes/features/today/today_header.dart';

const Size _phone = Size(384, 832);
const double _minTarget = 48;
const double _approvedDockSlot = 66;
const Key _exitKey = ValueKey<String>('viewer-exit');
const Key _closeSlotKey = ValueKey<String>('dock-close');
const Key _nextSlotKey = ValueKey<String>('dock-next');
const CaptureDayLine _dayLine = (lead: 'today', date: 'Monday, November 9');

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget home, {TargetPlatform platform = TargetPlatform.android}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: fieldNotesTheme(platform: platform, brightness: Brightness.dark),
    home: home,
  );
}

ViewerDockSlot _slot(Key key, String label) {
  return ViewerDockSlot(
    key: key,
    label: label,
    control: ViewerGlassCircle(
      grouped: true,
      label: label,
      glyph: const SizedBox.square(dimension: 16),
      onPressed: () {},
    ),
  );
}

Finder _slotBox(Key key) => find
    .ancestor(
      of: find.byKey(key),
      matching: find.byWidgetPredicate(
        (Widget widget) =>
            widget is ConstrainedBox &&
            widget.constraints.minWidth == viewerDockSlotWidth,
      ),
    )
    .first;

void _expectIconOnlyCircle(WidgetTester tester, Finder control, String name) {
  expect(tester.getSemantics(control), isSemantics(label: name));
  expect(find.text(name), findsNothing);
  expect(
    find.descendant(of: control, matching: find.byType(Text)),
    findsNothing,
  );
  final Pressable pressable = tester.widget<Pressable>(
    find
        .descendant(
          of: control,
          matching: find.byType(Pressable),
          matchRoot: true,
        )
        .first,
  );
  expect(pressable.iconOnly, isTrue);
  expect(pressable.shape, HoverShape.circle);
  final Size size = tester.getSize(control);
  expect(size.width, greaterThanOrEqualTo(_minTarget));
  expect(size.height, greaterThanOrEqualTo(_minTarget));
}

void main() {
  testWidgets('an icon-only button shows its name on long press on a phone', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    await tester.pumpWidget(
      _app(
        Center(
          child: Pressable(
            label: 'Close',
            iconOnly: true,
            onPressed: () {},
            child: const SizedBox.square(dimension: _minTarget),
          ),
        ),
      ),
    );

    expect(find.text('Close'), findsNothing);

    await tester.longPress(find.byType(Pressable));
    await tester.pump();

    expect(
      find.byWidgetPredicate(
        (Widget widget) => widget is Tooltip && widget.message == 'Close',
      ),
      findsOneWidget,
    );
    expect(find.text('Close'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('an icon-only button with no overlay above it builds without a '
      'tooltip', (WidgetTester tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Pressable(
            label: 'Close',
            iconOnly: true,
            onPressed: () {},
            child: const SizedBox.square(dimension: _minTarget),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Tooltip), findsNothing);
    expect(
      tester.getSemantics(find.byType(Pressable)),
      isSemantics(label: 'Close'),
    );
  });

  testWidgets('the viewer dock keeps its buttons together at the bottom '
      'centre', (WidgetTester tester) async {
    _usePhone(tester);
    await tester.pumpWidget(
      _app(
        ViewerDock(
          slots: <ViewerDockSlot?>[
            null,
            _slot(_closeSlotKey, 'Close'),
            _slot(_nextSlotKey, 'Next'),
          ],
        ),
      ),
    );

    final Rect row = tester.getRect(
      find
          .ancestor(of: find.byKey(_closeSlotKey), matching: find.byType(Row))
          .first,
    );
    expect((row.center.dx - _phone.width / 2).abs(), lessThanOrEqualTo(1));
    expect(row.width, closeTo(3 * _approvedDockSlot, 0.01));

    final Rect close = tester.getRect(_slotBox(_closeSlotKey));
    final Rect next = tester.getRect(_slotBox(_nextSlotKey));
    expect(close.width, closeTo(_approvedDockSlot, 0.01));
    expect(next.width, closeTo(_approvedDockSlot, 0.01));
    expect(close.left - row.left, closeTo(_approvedDockSlot, 0.01));
    expect(next.left - close.right, closeTo(0, 0.01));

    for (final Key key in <Key>[_closeSlotKey, _nextSlotKey]) {
      final Rect hit = tester.getRect(
        find.descendant(of: find.byKey(key), matching: find.byType(Pressable)),
      );
      expect(hit.width, greaterThanOrEqualTo(_minTarget));
      expect(hit.height, greaterThanOrEqualTo(_minTarget));
      expect(hit.bottom, closeTo(_phone.height - viewerDockLift, 0.01));
    }
    expect(find.text('Close'), findsNothing);
    expect(find.text('Next'), findsNothing);
  });

  testWidgets('the viewer exit is an icon-only circle', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    await tester.pumpWidget(
      _app(
        ViewerTopBar(
          centre: const SizedBox.shrink(),
          exitLabel: logViewerCloseLabel,
          onExit: () {},
          exitKey: _exitKey,
        ),
      ),
    );

    final Finder exit = find.byKey(_exitKey);
    _expectIconOnlyCircle(tester, exit, logViewerCloseLabel);
    final Size hit = tester.getSize(exit);
    expect(hit.width, hit.height);

    final Finder glass = find.descendant(
      of: exit,
      matching: find.byType(GlassSurface),
    );
    expect(glass, findsOneWidget);
    expect(tester.getSize(glass), const Size.square(viewerExitFace));
    expect(viewerExitFace, 38);
    expect(
      tester.widget<GlassSurface>(glass).borderRadius,
      BorderRadius.circular(viewerExitFace / 2),
    );
  });

  testWidgets('the today header and recorder buttons are icon-only circles', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    await tester.pumpWidget(
      ProviderScope(
        child: _app(
          const Scaffold(
            body: TodayHeader(
              greeting: 'Good morning',
              longDate: 'Monday, November 9',
              actions: <Widget>[TodayNewLogButton(date: '2026-11-09')],
            ),
          ),
        ),
      ),
    );

    _expectIconOnlyCircle(
      tester,
      find.byKey(todayNewLogButtonKey),
      todayNewLogLabel,
    );
    expect(
      find.descendant(
        of: find.byKey(todayNewLogButtonKey),
        matching: find.byWidgetPredicate(
          (Widget widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).shape == BoxShape.circle,
        ),
      ),
      findsWidgets,
    );

    await tester.pumpWidget(
      _app(
        RecorderSurface(
          dayLine: _dayLine,
          onLeave: () {},
          arrangement: RecorderArrangement.voice,
          centre: const SizedBox(width: 250, height: 250),
          status: const SizedBox(width: 200, height: 50),
          actions: const SizedBox(width: 240, height: 48),
        ),
      ),
    );

    _expectIconOnlyCircle(
      tester,
      find.byKey(recorderLeaveKey),
      recorderLeaveLabel,
    );
  });
}
