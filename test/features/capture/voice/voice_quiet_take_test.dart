import 'package:field_notes/data/media/device_storage.dart';
import 'package:field_notes/domain/services/capture_service.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/immersive/take_notice_line.dart';
import 'package:field_notes/features/capture/voice/voice_composer.dart';
import 'package:field_notes/features/capture/voice/voice_recorder.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_provider.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_sheet.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'voice_test_support.dart';

const Duration _second = Duration(seconds: 1);
const double _silence = 0;
const double _voice = 0.6;

class _SilentRecorder extends FakeVoiceRecorder {
  _SilentRecorder();

  bool _running = false;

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

class _Trigger extends StatelessWidget {
  const _Trigger();

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async => showVoiceComposer(context, '2026-12-21'),
      child: const Text('open'),
    );
  }
}

Widget _app({
  required VoiceRecorder recorder,
  required FakeCaptureService service,
}) {
  return ProviderScope(
    overrides: <Override>[
      voiceRecorderProvider.overrideWith((Ref ref) => recorder),
      captureServiceProvider.overrideWith((Ref ref) => service),
      deviceStorageProvider.overrideWithValue(const UnmeasuredDeviceStorage()),
      reflectionPromptsEnabledProvider.overrideWithValue(false),
      ...keptStepOverrides(),
    ],
    child: voiceHarness(const _Trigger()),
  );
}

Future<void> _openAndStart(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.tap(find.byKey(voiceRecordButtonKey));
  await tester.pump();
  await tester.pump(stageBreathDuration);
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _recordUntil(
  WidgetTester tester,
  _SilentRecorder recorder,
  Duration until,
) async {
  while (recorder.elapsed < until) {
    recorder.recordOneSecond(_silence);
    await tester.pump(_second);
  }
}

VoiceRecorderSheet _sheet(WidgetTester tester) =>
    tester.widget<VoiceRecorderSheet>(find.byType(VoiceRecorderSheet));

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
  expect(text, findsOneWidget, reason: line);
  expect(_shownOpacity(tester, text), 1, reason: line);
}

Future<void> _quietTenMinutes(
  WidgetTester tester,
  _SilentRecorder recorder,
) async {
  await _recordUntil(tester, recorder, const Duration(minutes: 4, seconds: 59));
  expect(find.text(stillRecordingMessage), findsNothing);
  expect(
    _shownOpacity(tester, find.byType(RecorderStatusLine)),
    0,
    reason: 'the recorder words fade during a take',
  );

  await _recordUntil(tester, recorder, const Duration(minutes: 5, seconds: 1));
  _expectFullyShown(tester, stillRecordingMessage);

  await _recordUntil(tester, recorder, const Duration(minutes: 7, seconds: 59));
  expect(find.text(stillRecordingMessage), findsNothing);
  expect(_shownOpacity(tester, find.byType(RecorderStatusLine)), 0);

  await _recordUntil(tester, recorder, const Duration(minutes: 8, seconds: 1));
  _expectFullyShown(tester, stillRecordingMessage);

  await _recordUntil(tester, recorder, const Duration(minutes: 9, seconds: 15));
  _expectFullyShown(tester, '$stillTherePrefix 0:45');

  await _recordUntil(tester, recorder, const Duration(minutes: 10));
  await tester.pump(const Duration(milliseconds: 600));
  expect(_sheet(tester).phase, VoiceRecorderPhase.paused);
  expect(recorder.pauseCalls, 1);
  _expectFullyShown(tester, pausedNothingHeardMessage);
  _expectFullyShown(tester, '10:00');
}

void main() {
  testWidgets('ten quiet minutes pause a voice take that can be kept', (
    WidgetTester tester,
  ) async {
    final _SilentRecorder recorder = _SilentRecorder()
      ..hearingNow = MicrophoneHearing.listening;
    final FakeCaptureService service = FakeCaptureService();
    await tester.pumpWidget(_app(recorder: recorder, service: service));
    await _openAndStart(tester);
    expect(_sheet(tester).phase, VoiceRecorderPhase.recording);

    await _quietTenMinutes(tester, recorder);

    await tester.pump(const Duration(minutes: 1));
    expect(find.text(pausedNothingHeardMessage), findsOneWidget);
    expect(recorder.pauseCalls, 1);

    await tester.tap(find.byKey(voiceSavePillKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await finishKeptName(tester);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    final VoiceCaptureRequest kept =
        service.requests.single as VoiceCaptureRequest;
    expect(kept.durationMs, const Duration(minutes: 10).inMilliseconds);
    expect(find.byType(VoiceRecorderSheet), findsNothing);
    expect(find.text(voiceSavedToastMessage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a paused voice take carries on', (WidgetTester tester) async {
    final _SilentRecorder recorder = _SilentRecorder()
      ..hearingNow = MicrophoneHearing.listening;
    final FakeCaptureService service = FakeCaptureService();
    await tester.pumpWidget(_app(recorder: recorder, service: service));
    await _openAndStart(tester);
    await _quietTenMinutes(tester, recorder);

    await tester.tap(find.byKey(voiceRecordButtonKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    recorder.hearingNow = MicrophoneHearing.hearing;
    recorder.hearings.add(MicrophoneHearing.hearing);
    recorder.recordOneSecond(_voice);
    await tester.pump(_second);
    await tester.pump(const Duration(milliseconds: 600));

    expect(_sheet(tester).phase, VoiceRecorderPhase.recording);
    expect(recorder.resumeCalls, 1);
    expect(find.text(pausedNothingHeardMessage), findsNothing);
    expect(find.byKey(takeNoticeLineKey), findsNothing);
    expect(_sheet(tester).elapsed, const Duration(minutes: 10, seconds: 1));
    expect(find.text('10:01'), findsWidgets);

    await _recordUntil(tester, recorder, const Duration(minutes: 14));
    expect(_sheet(tester).phase, VoiceRecorderPhase.recording);
    expect(recorder.pauseCalls, 1);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a long voice take is not cut off while saving', (
    WidgetTester tester,
  ) async {
    final _SilentRecorder recorder = _SilentRecorder();
    final FakeCaptureService service = FakeCaptureService(
      gate: Future<void>.delayed(const Duration(minutes: 2)),
    );
    await tester.pumpWidget(_app(recorder: recorder, service: service));
    await _openAndStart(tester);

    recorder.elapsed = const Duration(hours: 3);
    recorder.levels.add(_voice);
    await tester.tap(find.byKey(voiceSavePillKey));
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(find.text(voiceSavingStatus), findsOneWidget);
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await finishKeptName(tester);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();

    final VoiceCaptureRequest kept =
        service.requests.single as VoiceCaptureRequest;
    expect(kept.durationMs, const Duration(hours: 3).inMilliseconds);
    expect(find.text(voiceSaveTimeoutMessage), findsNothing);
    expect(find.byKey(voiceErrorKey), findsNothing);
    expect(find.byType(VoiceRecorderSheet), findsNothing);
    expect(find.text(voiceSavedToastMessage), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
