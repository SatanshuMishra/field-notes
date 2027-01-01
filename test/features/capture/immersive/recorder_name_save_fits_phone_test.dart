import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/video/video_recorder_sheet.dart';
import 'package:field_notes/features/capture/video/video_shutter.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_sheet.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const List<Size> _phones = <Size>[
  Size(412, 915),
  Size(360, 780),
  Size(320, 640),
];

const List<(Size, double)> _largeTextPhones = <(Size, double)>[
  (Size(412, 915), 1.5),
  (Size(360, 780), 1.3),
  (Size(360, 780), 1.5),
  (Size(320, 640), 1.3),
  (Size(320, 640), 1.5),
];

void _usePhone(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

RecorderKeptName _keptName(
  TextEditingController name, {
  required bool silent,
  VoidCallback? onSave,
  VoidCallback? onLetGo,
}) => RecorderKeptName(
  controller: name,
  suggestedName: 'Wednesday afternoon',
  day: DateTime(2026, 12, 16),
  onSave: onSave ?? () {},
  silent: silent,
  onLetGo: silent ? (onLetGo ?? () {}) : null,
);

Widget _app(Widget sheet) => ProviderScope(
  overrides: <Override>[
    reflectionPromptsEnabledProvider.overrideWithValue(true),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: fieldNotesTheme(
      platform: TargetPlatform.android,
      brightness: Brightness.dark,
    ),
    home: Scaffold(body: sheet),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump(const Duration(seconds: 1));
}

void _expectWholeLabel(WidgetTester tester, String label) {
  final Finder text = find.descendant(
    of: find.byKey(recorderNameSaveKey),
    matching: find.text(label),
  );
  expect(text, findsOneWidget);
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(text);
  expect(
    paragraph.didExceedMaxLines,
    isFalse,
    reason: 'the save button cuts "$label" short',
  );
  final TextPainter whole = TextPainter(
    text: paragraph.text,
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  addTearDown(whole.dispose);
  expect(paragraph.size.width, greaterThanOrEqualTo(whole.width - 0.5));
}

void _expectBothFit(WidgetTester tester, Size phone) {
  final Rect save = tester.getRect(find.byKey(recorderNameSaveKey));
  final Rect letGo = tester.getRect(find.byKey(recorderNameLetGoKey));
  expect(save.left, greaterThanOrEqualTo(0));
  expect(save.right, lessThanOrEqualTo(phone.width));
  expect(letGo.left, greaterThanOrEqualTo(0));
  expect(letGo.right, lessThanOrEqualTo(save.left));
  expect(save.height, greaterThanOrEqualTo(48));
  expect(letGo.height, greaterThanOrEqualTo(48));
  expect(find.text(letGoConfirmLabel), findsOneWidget);
}

void _expectBothWholeOnScreen(WidgetTester tester, Size phone) {
  final Rect save = tester.getRect(find.byKey(recorderNameSaveKey));
  final Rect letGo = tester.getRect(find.byKey(recorderNameLetGoKey));
  for (final Rect button in <Rect>[save, letGo]) {
    expect(button.left, greaterThanOrEqualTo(0));
    expect(button.right, lessThanOrEqualTo(phone.width));
    expect(button.top, greaterThanOrEqualTo(0));
    expect(button.bottom, lessThanOrEqualTo(phone.height));
    expect(button.height, greaterThanOrEqualTo(48));
  }
  expect(save.overlaps(letGo), isFalse);
  final Finder letGoText = find.descendant(
    of: find.byKey(recorderNameLetGoKey),
    matching: find.text(letGoConfirmLabel),
  );
  final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
    letGoText,
  );
  expect(paragraph.didExceedMaxLines, isFalse);
  expect(
    tester.getRect(letGoText).right,
    lessThanOrEqualTo(letGo.right + 0.5),
    reason: 'Let it go runs past its own button',
  );
}

Future<void> _expectEdgesPress(
  WidgetTester tester, {
  required List<int> saves,
  required List<int> letGos,
}) async {
  final Rect save = tester.getRect(find.byKey(recorderNameSaveKey));
  await tester.tapAt(Offset(save.right - 3, save.center.dy));
  await tester.pump();
  expect(saves, hasLength(1), reason: 'the right end of Save does not save');
  await tester.tapAt(Offset(save.left + 3, save.center.dy));
  await tester.pump();
  expect(saves, hasLength(2), reason: 'the left end of Save does not save');
  final Rect letGo = tester.getRect(find.byKey(recorderNameLetGoKey));
  await tester.tapAt(letGo.center);
  await tester.pump();
  expect(letGos, hasLength(1));
}

void _expectOrbWholeOrAbsent(WidgetTester tester, {required Key beside}) {
  final Finder orb = find.byKey(videoShutterKey);
  if (orb.evaluate().isEmpty) {
    return;
  }
  final Rect shutter = tester.getRect(orb);
  expect(shutter.width, videoShutterDiameter(sidebar: false));
  expect(
    shutter.right,
    lessThanOrEqualTo(tester.getRect(find.byKey(beside)).left),
  );
}

void main() {
  for (final Size phone in _phones) {
    final String size = '${phone.width.toInt()}x${phone.height.toInt()}';

    testWidgets(
      'a silent video take on a $size phone shows Let it go and the whole Save anyway label',
      (WidgetTester tester) async {
        final TextEditingController name = TextEditingController();
        addTearDown(name.dispose);
        _usePhone(tester, phone);
        await tester.pumpWidget(
          _app(
            VideoRecorderSheet(
              phase: VideoRecorderPhase.kept,
              cameraOn: false,
              elapsed: const Duration(minutes: 1, seconds: 11),
              hearing: MicrophoneHearing.listening,
              kept: _keptName(name, silent: true),
              onStart: () {},
              onStop: () {},
              onLeave: () {},
            ),
          ),
        );
        await _settle(tester);

        expect(tester.takeException(), isNull);
        _expectWholeLabel(tester, recorderNameSaveAnywayLabel);
        _expectBothFit(tester, phone);
        _expectOrbWholeOrAbsent(tester, beside: recorderNameLetGoKey);
      },
    );

    testWidgets(
      'a heard video take on a $size phone shows the whole Save label',
      (WidgetTester tester) async {
        final TextEditingController name = TextEditingController();
        addTearDown(name.dispose);
        _usePhone(tester, phone);
        await tester.pumpWidget(
          _app(
            VideoRecorderSheet(
              phase: VideoRecorderPhase.kept,
              cameraOn: false,
              elapsed: const Duration(minutes: 1, seconds: 11),
              kept: _keptName(name, silent: false),
              onStart: () {},
              onStop: () {},
              onLeave: () {},
            ),
          ),
        );
        await _settle(tester);

        expect(tester.takeException(), isNull);
        _expectWholeLabel(tester, recorderNameSaveLabel);
        expect(find.byKey(videoShutterKey), findsOneWidget);
        _expectOrbWholeOrAbsent(tester, beside: recorderNameSaveKey);
      },
    );

    testWidgets(
      'a silent voice take on a $size phone shows Let it go and the whole Save anyway label',
      (WidgetTester tester) async {
        final TextEditingController name = TextEditingController();
        addTearDown(name.dispose);
        _usePhone(tester, phone);
        await tester.pumpWidget(
          _app(
            VoiceRecorderSheet(
              phase: VoiceRecorderPhase.kept,
              elapsed: const Duration(seconds: 48),
              hearing: MicrophoneHearing.listening,
              kept: _keptName(name, silent: true),
              onStart: () {},
              onStop: () {},
              onCancel: () {},
            ),
          ),
        );
        await _settle(tester);

        expect(tester.takeException(), isNull);
        _expectWholeLabel(tester, recorderNameSaveAnywayLabel);
        _expectBothFit(tester, phone);
      },
    );
  }
  for (final (Size phone, double scale) in _largeTextPhones) {
    final String size =
        '${phone.width.toInt()}x${phone.height.toInt()} phone at ${scale}x text';

    testWidgets(
      'a silent video take on a $size keeps Let it go and Save anyway whole and pressable',
      (WidgetTester tester) async {
        final TextEditingController name = TextEditingController();
        addTearDown(name.dispose);
        final List<int> saves = <int>[];
        final List<int> letGos = <int>[];
        _usePhone(tester, phone, textScale: scale);
        await tester.pumpWidget(
          _app(
            VideoRecorderSheet(
              phase: VideoRecorderPhase.kept,
              cameraOn: false,
              elapsed: const Duration(minutes: 1, seconds: 11),
              hearing: MicrophoneHearing.listening,
              kept: _keptName(
                name,
                silent: true,
                onSave: () => saves.add(1),
                onLetGo: () => letGos.add(1),
              ),
              onStart: () {},
              onStop: () {},
              onLeave: () {},
            ),
          ),
        );
        await _settle(tester);

        expect(tester.takeException(), isNull);
        _expectWholeLabel(tester, recorderNameSaveAnywayLabel);
        _expectBothWholeOnScreen(tester, phone);
        _expectOrbWholeOrAbsent(tester, beside: recorderNameLetGoKey);
        await _expectEdgesPress(tester, saves: saves, letGos: letGos);
      },
    );

    testWidgets(
      'a silent voice take on a $size keeps Let it go and Save anyway whole and pressable',
      (WidgetTester tester) async {
        final TextEditingController name = TextEditingController();
        addTearDown(name.dispose);
        final List<int> saves = <int>[];
        final List<int> letGos = <int>[];
        _usePhone(tester, phone, textScale: scale);
        await tester.pumpWidget(
          _app(
            VoiceRecorderSheet(
              phase: VoiceRecorderPhase.kept,
              elapsed: const Duration(seconds: 48),
              hearing: MicrophoneHearing.listening,
              kept: _keptName(
                name,
                silent: true,
                onSave: () => saves.add(1),
                onLetGo: () => letGos.add(1),
              ),
              onStart: () {},
              onStop: () {},
              onCancel: () {},
            ),
          ),
        );
        await _settle(tester);

        expect(tester.takeException(), isNull);
        _expectWholeLabel(tester, recorderNameSaveAnywayLabel);
        _expectBothWholeOnScreen(tester, phone);
        await _expectEdgesPress(tester, saves: saves, letGos: letGos);
      },
    );
  }
}
