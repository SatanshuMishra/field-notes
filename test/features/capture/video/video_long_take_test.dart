import 'dart:async';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/media/device_storage.dart';
import 'package:field_notes/domain/services/capture_service.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/immersive/take_notice_line.dart';
import 'package:field_notes/features/capture/video/video_composer.dart';
import 'package:field_notes/features/capture/video/video_recorder.dart';
import 'package:field_notes/features/capture/video/video_recorder_provider.dart';
import 'package:field_notes/features/capture/video/video_recorder_sheet.dart';
import 'package:field_notes/features/capture/voice/voice_recorder.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'video_test_support.dart';

const String _date = '2026-12-21';
const String _openLabel = 'open';
const Duration _second = Duration(seconds: 1);
const Duration _step = Duration(milliseconds: 50);
const Duration _fade = Duration(milliseconds: 600);
const double _silence = 0;
const double _voice = 0.6;

final RegExp _limitWords = RegExp(r'minute|Auto-stop');

abstract interface class _Take {
  Duration get time;

  void recordOneSecond(double level);
}

class _Camera extends FakeVideoRecorder implements _Take {
  _Camera() : super(supportsPause: true);

  final StreamController<double> levels = StreamController<double>.broadcast();
  bool _running = false;

  @override
  Duration get time => elapsedValue;

  @override
  Stream<double> get level => levels.stream;

  @override
  void recordOneSecond(double level) {
    if (!_running) {
      return;
    }
    elapsedValue += _second;
    levels.add(level);
  }

  @override
  Future<void> start() async {
    await super.start();
    _running = true;
  }

  @override
  Future<void> pause() async {
    await super.pause();
    _running = false;
  }

  @override
  Future<void> resume() async {
    await super.resume();
    _running = true;
  }

  @override
  Future<VideoRecording> stop() async {
    await super.stop();
    _running = false;
    final int durationMs = elapsedValue.inMilliseconds;
    return VideoRecording(
      media: CaptureBytes(
        bytes: const <int>[1, 2, 3],
        mime: 'video/mp4',
        durationMs: durationMs,
      ),
      durationMs: durationMs,
      thumbnail: const CaptureBytes(bytes: <int>[7, 8], mime: 'image/jpeg'),
    );
  }
}

class _Microphone extends CameraOffVoiceRecorder implements _Take {
  _Microphone();

  bool _running = false;

  @override
  Duration get time => elapsed;

  @override
  void recordOneSecond(double level) {
    if (!_running) {
      return;
    }
    elapsed += _second;
    levels.add(level);
  }

  @override
  Future<void> start() async {
    await super.start();
    _running = true;
  }

  @override
  Future<void> pause() async {
    await super.pause();
    _running = false;
  }

  @override
  Future<void> resume() async {
    await super.resume();
    _running = true;
  }

  @override
  Future<VoiceRecording> stop() async {
    await super.stop();
    _running = false;
    final int durationMs = elapsed.inMilliseconds;
    return VoiceRecording(
      media: CaptureBytes(
        bytes: const <int>[1, 2, 3],
        mime: 'audio/mp4',
        durationMs: durationMs,
      ),
      durationMs: durationMs,
    );
  }
}

Future<void> _pumpComposer(
  WidgetTester tester, {
  required _Camera camera,
  required _Microphone microphone,
  required FakeCaptureService service,
}) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        videoRecorderProvider.overrideWith((Ref ref) => camera),
        voiceRecorderProvider.overrideWith((Ref ref) => microphone),
        captureServiceProvider.overrideWith((Ref ref) => service),
        deviceStorageProvider.overrideWithValue(
          const UnmeasuredDeviceStorage(),
        ),
        reflectionPromptsOff(),
        ...keptStepOverrides(),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => Align(
              alignment: Alignment.bottomLeft,
              child: TextButton(
                onPressed: () => showVideoComposer(context, _date),
                child: const Text(_openLabel),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 14; i++) {
    await tester.pump(_step);
  }
}

Future<void> _open(WidgetTester tester, {required bool cameraOn}) async {
  await tester.tap(find.text(_openLabel));
  await tester.pump();
  await tester.pump(_fade);
  await _settle(tester);
  expect(_sheet(tester).phase, VideoRecorderPhase.idle);
  if (!cameraOn) {
    await tester.tap(find.byKey(videoCameraKey));
    await tester.pump();
    await _settle(tester);
    expect(_sheet(tester).cameraOn, isFalse);
  }
}

Future<void> _startNow(WidgetTester tester) async {
  await tester.tap(find.byKey(videoShutterKey));
  await tester.pump();
  await tester.tap(find.byKey(videoShutterKey));
  await tester.pump();
  await _settle(tester);
  expect(_sheet(tester).phase, VideoRecorderPhase.recording);
}

Future<void> _keep(WidgetTester tester) async {
  await tester.tap(find.byKey(videoSaveCircleKey));
  await tester.pump();
  await _settle(tester);
  await finishKeptName(tester);
  await _settle(tester);
}

Future<void> _closeAll(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  debugDefaultTargetPlatformOverride = null;
}

VideoRecorderSheet _sheet(WidgetTester tester) =>
    tester.widget<VideoRecorderSheet>(find.byType(VideoRecorderSheet));

Finder _limitLines() => find.byWidgetPredicate(
  (Widget widget) => widget is Text && _limitWords.hasMatch(widget.data ?? ''),
  skipOffstage: false,
);

double _shownOpacity(WidgetTester tester, Finder finder) {
  double opacity = 1;
  RenderObject? node = tester.renderObject(finder);
  while (node != null) {
    if (node is RenderAnimatedOpacity) {
      opacity *= node.opacity.value;
    } else if (node is RenderOpacity) {
      opacity *= node.opacity;
    }
    node = node.parent;
  }
  return opacity;
}

void _expectFullyShown(WidgetTester tester, String line) {
  final Finder text = find.text(line);
  expect(text, findsWidgets, reason: line);
  expect(_shownOpacity(tester, text.first), 1, reason: line);
}

Future<void> _recordUntil(
  WidgetTester tester,
  _Take take,
  Duration until, {
  double Function(Duration at) levelAt = _alwaysSilent,
}) async {
  while (take.time < until) {
    take.recordOneSecond(levelAt(take.time + _second));
    await tester.pump(_second);
  }
}

double _alwaysSilent(Duration at) => _silence;

double _voiceEveryMinute(Duration at) =>
    at.inSeconds % Duration.secondsPerMinute == 0 ? _voice : _silence;

Future<void> _quietTenMinutes(WidgetTester tester, _Take take) async {
  await _recordUntil(tester, take, const Duration(minutes: 4, seconds: 59));
  expect(find.text(stillRecordingMessage), findsNothing);
  expect(
    _shownOpacity(tester, find.byType(RecorderStatusLine)),
    0,
    reason: 'the recorder words fade during a take',
  );

  await _recordUntil(tester, take, const Duration(minutes: 5, seconds: 1));
  _expectFullyShown(tester, stillRecordingMessage);

  await _recordUntil(tester, take, const Duration(minutes: 7, seconds: 59));
  expect(find.text(stillRecordingMessage), findsNothing);
  expect(_shownOpacity(tester, find.byType(RecorderStatusLine)), 0);

  await _recordUntil(tester, take, const Duration(minutes: 8, seconds: 1));
  _expectFullyShown(tester, stillRecordingMessage);

  await _recordUntil(tester, take, const Duration(minutes: 9, seconds: 15));
  _expectFullyShown(tester, '$stillTherePrefix 0:45');

  await _recordUntil(tester, take, const Duration(minutes: 10));
  await tester.pump(_fade);
  expect(_sheet(tester).phase, VideoRecorderPhase.paused);
  _expectFullyShown(tester, pausedNothingHeardMessage);
  _expectFullyShown(tester, '10:00');
}

void main() {
  testWidgets('a video take runs past thirty minutes', (
    WidgetTester tester,
  ) async {
    final _Camera camera = _Camera();
    final FakeCaptureService service = FakeCaptureService();
    await _pumpComposer(
      tester,
      camera: camera,
      microphone: _Microphone(),
      service: service,
    );
    await _open(tester, cameraOn: true);
    expect(_limitLines(), findsNothing);
    await _startNow(tester);

    while (camera.time < const Duration(minutes: 40)) {
      camera.recordOneSecond(_voiceEveryMinute(camera.time + _second));
      await tester.pump(_second);
      expect(_limitLines(), findsNothing, reason: '${camera.time}');
    }

    expect(_sheet(tester).phase, VideoRecorderPhase.recording);
    expect(_sheet(tester).elapsed, const Duration(minutes: 40));
    expect(find.text('40:00'), findsWidgets);
    expect(camera.stopCalls, 0);
    expect(camera.pauseCalls, 0);
    expect(service.requests, isEmpty);

    await _closeAll(tester);
  });

  testWidgets('ten quiet minutes pause a video take', semanticsEnabled: false, (
    WidgetTester tester,
  ) async {
    for (final bool cameraOn in <bool>[true, false]) {
      final _Camera camera = _Camera();
      final _Microphone microphone = _Microphone()
        ..hearingNow = MicrophoneHearing.listening;
      final FakeCaptureService service = FakeCaptureService();
      await _pumpComposer(
        tester,
        camera: camera,
        microphone: microphone,
        service: service,
      );
      await _open(tester, cameraOn: cameraOn);
      await _startNow(tester);
      final _Take take = cameraOn ? camera : microphone;

      await _quietTenMinutes(tester, take);
      await tester.pump(const Duration(minutes: 1));
      expect(find.text(pausedNothingHeardMessage), findsOneWidget);
      expect(
        cameraOn ? camera.pauseCalls : microphone.pauseCalls,
        1,
        reason: 'camera on: $cameraOn',
      );

      await _keep(tester);

      final CaptureRequest kept = service.requests.single;
      final int keptMs = switch (kept) {
        VideoCaptureRequest(:final int durationMs) => durationMs,
        VoiceCaptureRequest(:final int durationMs) => durationMs,
        _ => -1,
      };
      expect(
        kept,
        cameraOn ? isA<VideoCaptureRequest>() : isA<VoiceCaptureRequest>(),
      );
      expect(keptMs, const Duration(minutes: 10).inMilliseconds);
      expect(find.byType(VideoRecorderSheet), findsNothing);

      await _closeAll(tester);
    }
  });

  testWidgets('a long video take is not cut off while saving', (
    WidgetTester tester,
  ) async {
    final _Camera camera = _Camera();
    final FakeCaptureService service = FakeCaptureService(
      gate: Future<void>.delayed(const Duration(minutes: 2)),
    );
    await _pumpComposer(
      tester,
      camera: camera,
      microphone: _Microphone(),
      service: service,
    );
    await _open(tester, cameraOn: true);
    await _startNow(tester);

    camera.elapsedValue = const Duration(hours: 3);
    camera.levels.add(_voice);
    await tester.tap(find.byKey(videoSaveCircleKey));
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(_sheet(tester).phase, VideoRecorderPhase.saving);
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await _settle(tester);
    await finishKeptName(tester);
    await _settle(tester);

    final VideoCaptureRequest kept =
        service.requests.single as VideoCaptureRequest;
    expect(kept.durationMs, const Duration(hours: 3).inMilliseconds);
    expect(find.text(videoSaveTimeoutMessage), findsNothing);
    expect(find.text(unexpectedVideoSaveMessage), findsNothing);
    expect(find.byType(VideoRecorderSheet), findsNothing);
    expect(find.text(videoSavedToastMessage), findsOneWidget);

    await _closeAll(tester);
  });
}
