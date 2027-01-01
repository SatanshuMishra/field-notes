import 'dart:async';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/services/capture_service.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/voice/voice_recorder.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_sheet.dart';
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../day_detail/support/day_detail_harness.dart'
    show FakeJournalRepository;
import '../../sound/support/fake_sound_player.dart';

Widget voiceHarness(Widget child) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: Center(child: child)),
  );
}

Widget voiceSheetHarness(Widget child) {
  return ProviderScope(
    overrides: <Override>[
      reflectionPromptsEnabledProvider.overrideWithValue(false),
    ],
    child: voiceHarness(child),
  );
}

Override quietSounds([FakeSoundPlayer? player]) =>
    soundPlayerProvider.overrideWithValue(player ?? FakeSoundPlayer());

List<Override> keptStepOverrides() => <Override>[
  quietSounds(),
  soundEnabledProvider.overrideWithValue(true),
  journalRepositoryProvider.overrideWithValue(FakeJournalRepository()),
];

Future<void> finishKeptName(WidgetTester tester) async {
  for (int step = 0; step < 20; step++) {
    if (find.byKey(recorderNameSaveKey).evaluate().isNotEmpty) {
      break;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.tap(find.byKey(recorderNameSaveKey));
  await tester.pump();
}

Future<void> startVoiceTake(WidgetTester tester) async {
  await tester.tap(find.byKey(voiceRecordButtonKey));
  await tester.pump();
  await tester.tap(find.byKey(voiceRecordButtonKey));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

class FakeVoiceRecorder implements VoiceRecorder {
  FakeVoiceRecorder({
    this.permission = true,
    this.recording,
    this.startError,
    this.stopError,
  });

  final bool permission;
  final VoiceRecording? recording;
  final VoiceRecorderException? startError;
  final VoiceRecorderException? stopError;

  @override
  Duration elapsed = Duration.zero;

  final StreamController<double> levels = StreamController<double>.broadcast();

  final StreamController<MicrophoneHearing> hearings =
      StreamController<MicrophoneHearing>.broadcast();

  @override
  Stream<double> get level => levels.stream;

  @override
  Stream<MicrophoneHearing> get hearing => hearings.stream;

  MicrophoneHearing _hearingNow = MicrophoneHearing.hearing;
  bool _takeHeardSound = true;

  @override
  MicrophoneHearing get hearingNow => _hearingNow;

  set hearingNow(MicrophoneHearing next) {
    _hearingNow = next;
    _takeHeardSound = _takeHeardSound || next == MicrophoneHearing.hearing;
  }

  @override
  bool get takeHeardSound => _takeHeardSound;

  int openCalls = 0;
  int closeCalls = 0;
  int startCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;
  int releaseSavedCalls = 0;
  final List<VoiceRecording> savedReleases = <VoiceRecording>[];

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<void> open() async {
    openCalls++;
  }

  @override
  Future<void> close() async {
    closeCalls++;
  }

  @override
  Future<void> start() async {
    startCalls++;
    _takeHeardSound = _hearingNow == MicrophoneHearing.hearing;
    final VoiceRecorderException? error = startError;
    if (error != null) {
      throw error;
    }
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
  }

  @override
  Future<void> resume() async {
    resumeCalls++;
  }

  @override
  Future<VoiceRecording> stop() async {
    stopCalls++;
    final VoiceRecorderException? error = stopError;
    if (error != null) {
      throw error;
    }
    return recording ??
        const VoiceRecording(
          media: CaptureBytes(
            bytes: <int>[1, 2, 3],
            mime: 'audio/mp4',
            durationMs: 4200,
          ),
          durationMs: 4200,
        );
  }

  @override
  Future<void> releaseSaved(VoiceRecording recording) async {
    releaseSavedCalls++;
    savedReleases.add(recording);
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

class FakeCaptureService implements CaptureService {
  FakeCaptureService({this.failure, this.gate});

  final CaptureException? failure;
  final Future<void>? gate;
  final List<CaptureRequest> requests = <CaptureRequest>[];

  @override
  Future<CaptureResult> capture(CaptureRequest request) async {
    requests.add(request);
    final Future<void>? gate = this.gate;
    if (gate != null) {
      await gate;
    }
    final CaptureException? error = failure;
    if (error != null) {
      throw error;
    }
    final Day day = Day(
      id: 'day-1',
      date: request.date,
      createdAt: 0,
      updatedAt: 0,
    );
    final Entry entry = Entry(
      id: 'entry-1',
      dayId: day.id,
      type: request.type,
      createdAt: 0,
      updatedAt: 0,
    );
    return CaptureResult(day: day, entry: entry, photos: const <EntryPhoto>[]);
  }
}
