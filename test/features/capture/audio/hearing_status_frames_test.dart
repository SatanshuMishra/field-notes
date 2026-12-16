import 'dart:io';
import 'dart:ui' as ui;

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/capture/audio/hearing_status_line.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_sheet.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

const Size _desktop = Size(1200, 760);
const String _framesFolder = 'build/ship_1_14';
const int _friendQuestion = 2;
const Duration _fade = Duration(milliseconds: 300);
const Key _frameKey = ValueKey<String>('hearing-frame');

void _useDesktop(WidgetTester tester) {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _framed(Widget home, Brightness brightness) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: fieldNotesTheme(
    platform: TargetPlatform.windows,
    brightness: brightness,
  ),
  builder: (BuildContext context, Widget? child) =>
      RepaintBoundary(key: _frameKey, child: child),
  home: home,
);

Future<void> _pumpVoice(
  WidgetTester tester, {
  required VoiceRecorderPhase phase,
  required Duration elapsed,
  required MicrophoneHearing hearing,
  Brightness brightness = Brightness.light,
}) async {
  _useDesktop(tester);
  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey<String>('${phase.name}-${hearing.name}-${brightness.name}'),
      overrides: <Override>[
        reflectionPromptsEnabledProvider.overrideWithValue(true),
      ],
      child: _framed(
        Scaffold(
          body: VoiceRecorderSheet(
            phase: phase,
            elapsed: elapsed,
            hearing: hearing,
            questionIndex: _friendQuestion,
            onStart: () {},
            onStop: () {},
            onCancel: () {},
            onPause: () {},
            onDiscard: () {},
          ),
        ),
        brightness,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(_fade);
}

Future<File> _write(WidgetTester tester, String name) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_frameKey));
  final Uint8List? png = await tester.runAsync<Uint8List?>(() async {
    final ui.Image image = await boundary.toImage();
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  });
  if (png == null) {
    throw StateError('The $name frame could not be encoded as PNG.');
  }
  final File file = File('$_framesFolder/$name.png');
  await tester.runAsync(() async {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(png, flush: true);
  });
  return file;
}

void _expectWritten(File file) {
  expect(file.existsSync(), isTrue);
  expect(file.lengthSync(), greaterThan(0));
}

void main() {
  setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.windows);

  testWidgets('renders the nothing-heard line', (WidgetTester tester) async {
    try {
      await _pumpVoice(
        tester,
        phase: VoiceRecorderPhase.recording,
        elapsed: const Duration(seconds: 16),
        hearing: MicrophoneHearing.listening,
      );
      expect(find.text(nothingHeardMessage), findsOneWidget);

      _expectWritten(await _write(tester, 'recorder-unheard'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }, semanticsEnabled: false);

  testWidgets('renders the unplugged line in light and dark', (
    WidgetTester tester,
  ) async {
    try {
      for (final Brightness brightness in Brightness.values) {
        await _pumpVoice(
          tester,
          phase: VoiceRecorderPhase.recording,
          elapsed: const Duration(minutes: 1, seconds: 14),
          hearing: MicrophoneHearing.unplugged,
          brightness: brightness,
        );
        expect(find.text(unpluggedMessage), findsOneWidget);

        _expectWritten(
          await _write(tester, 'recorder-unplugged-${brightness.name}'),
        );
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }, semanticsEnabled: false);

  testWidgets('renders the ready and thinking states', (
    WidgetTester tester,
  ) async {
    try {
      await _pumpVoice(
        tester,
        phase: VoiceRecorderPhase.idle,
        elapsed: Duration.zero,
        hearing: MicrophoneHearing.listening,
      );
      expect(find.textContaining(stageIdleStatus), findsOneWidget);
      expect(find.byKey(hearingStatusLineKey), findsNothing);
      _expectWritten(await _write(tester, 'recorder-ready'));

      await _pumpVoice(
        tester,
        phase: VoiceRecorderPhase.recording,
        elapsed: const Duration(seconds: 42),
        hearing: MicrophoneHearing.hearing,
      );
      expect(find.text(stageRecordingStatus), findsOneWidget);
      expect(find.byKey(hearingStatusLineKey), findsNothing);
      _expectWritten(await _write(tester, 'recorder-thinking'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }, semanticsEnabled: false);

  testWidgets('renders the silent take note', (WidgetTester tester) async {
    try {
      final TextEditingController name = TextEditingController();
      addTearDown(name.dispose);
      _useDesktop(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            reflectionPromptsEnabledProvider.overrideWithValue(true),
          ],
          child: _framed(
            Scaffold(
              body: VoiceRecorderSheet(
                phase: VoiceRecorderPhase.kept,
                elapsed: const Duration(seconds: 48),
                hearing: MicrophoneHearing.opening,
                kept: RecorderKeptName(
                  controller: name,
                  suggestedName: 'Monday evening',
                  day: DateTime(2026, 12, 14),
                  onSave: () {},
                  silent: true,
                  onLetGo: () {},
                ),
                onStart: () {},
                onStop: () {},
                onCancel: () {},
              ),
            ),
            Brightness.light,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Monday evening'), findsOneWidget);
      expect(find.text(noSoundMessage), findsOneWidget);
      expect(find.text(recorderNameSaveAnywayLabel), findsOneWidget);
      _expectWritten(await _write(tester, 'recorder-silent'));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }, semanticsEnabled: false);
}
