import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/capture/video/video_composer.dart';
import 'package:field_notes/features/capture/video/video_recorder_provider.dart';
import 'package:field_notes/features/capture/video/video_recorder_sheet.dart';
import 'package:field_notes/features/capture/voice/voice_composer.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_provider.dart';
import 'package:field_notes/features/capture/voice/voice_recorder_sheet.dart';
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../day_detail/support/day_detail_harness.dart'
    show FakeJournalRepository;
import '../../sound/support/fake_sound_player.dart';
import '../video/video_test_support.dart';
import '../voice/voice_test_support.dart' show startVoiceTake;

enum _Recorder { voice, video }

enum _Exit { escape, backGesture }

const String _date = '2026-09-28';
const String _openLabel = 'open';
const String _suggested = 'Friday evening';
const String _entryId = 'entry-1';
const Size _desktopWindow = Size(1280, 800);
const Size _phoneWindow = Size(384, 832);
const Duration _step = Duration(milliseconds: 50);
const int _settleSteps = 20;

class _FlakyTitleJournal extends FakeJournalRepository {
  _FlakyTitleJournal({required this.refusalsLeft});

  int refusalsLeft;
  int attempts = 0;

  @override
  Future<void> setEntryTitle(String entryId, String? title) async {
    attempts++;
    if (refusalsLeft > 0) {
      refusalsLeft--;
      throw StateError('title write refused');
    }
    return super.setEntryTitle(entryId, title);
  }
}

class _Rig {
  _Rig(this.kind, this.journal);

  final _Recorder kind;
  final _FlakyTitleJournal journal;
  final FakeCaptureService service = FakeCaptureService();
  final CameraOffVoiceRecorder voice = CameraOffVoiceRecorder();
  final FakeVideoRecorder video = FakeVideoRecorder(supportsPause: true);
  final FakeSoundPlayer sound = FakeSoundPlayer();
  final List<String?> results = <String?>[];

  String get savedToast =>
      kind == _Recorder.voice ? voiceSavedToastMessage : videoSavedToastMessage;

  Key get keepKey =>
      kind == _Recorder.voice ? voiceSavePillKey : videoSaveCircleKey;

  Finder get sheet => kind == _Recorder.voice
      ? find.byType(VoiceRecorderSheet)
      : find.byType(VideoRecorderSheet);
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < _settleSteps; i++) {
    await tester.pump(_step);
  }
}

Future<_Rig> _openRecorder(
  WidgetTester tester,
  _Recorder kind, {
  required int refusals,
  required bool phone,
}) async {
  final TargetPlatform platform = phone
      ? TargetPlatform.android
      : TargetPlatform.macOS;
  debugDefaultTargetPlatformOverride = platform;
  tester.view.physicalSize = phone ? _phoneWindow : _desktopWindow;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Rig rig = _Rig(kind, _FlakyTitleJournal(refusalsLeft: refusals));
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        journalRepositoryProvider.overrideWithValue(rig.journal),
        captureServiceProvider.overrideWith((Ref ref) => rig.service),
        voiceRecorderProvider.overrideWith((Ref ref) => rig.voice),
        videoRecorderProvider.overrideWith((Ref ref) => rig.video),
        todayClockProvider.overrideWithValue(
          () => DateTime(2026, 9, 25, 19, 30),
        ),
        soundPlayerProvider.overrideWithValue(rig.sound),
        soundEnabledProvider.overrideWithValue(false),
        reflectionPromptsEnabledProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () async => rig.results.add(
                kind == _Recorder.voice
                    ? await showVoiceComposer(context, _date)
                    : await showVideoComposer(context, _date),
              ),
              child: const Text(_openLabel),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_openLabel));
  await tester.pump();
  await _settle(tester);
  return rig;
}

Future<void> _recordAndKeep(WidgetTester tester, _Rig rig) async {
  if (rig.kind == _Recorder.voice) {
    await startVoiceTake(tester);
  } else {
    await tester.tap(find.byKey(videoShutterKey));
    await tester.pump();
    await tester.tap(find.byKey(videoShutterKey));
    await tester.pump();
    await _settle(tester);
  }
  await tester.tap(find.byKey(rig.keepKey));
  await tester.pump();
  await _settle(tester);
}

Future<void> _leaveNameStep(WidgetTester tester, _Exit exit) async {
  switch (exit) {
    case _Exit.escape:
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    case _Exit.backGesture:
      await tester.binding.handlePopRoute();
  }
  await _settle(tester);
}

void _recorderTest(String description, WidgetTesterCallback body) {
  testWidgets(description, (WidgetTester tester) async {
    try {
      await body(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  final List<({_Recorder kind, _Exit exit})> leaves =
      <({_Recorder kind, _Exit exit})>[
        (kind: _Recorder.voice, exit: _Exit.escape),
        (kind: _Recorder.video, exit: _Exit.escape),
        (kind: _Recorder.voice, exit: _Exit.backGesture),
        (kind: _Recorder.video, exit: _Exit.backGesture),
      ];

  for (final ({_Recorder kind, _Exit exit}) leave in leaves) {
    _recorderTest(
      '${leave.kind.name}: ${leave.exit.name} after the grey name failed to '
      'save stores it before closing',
      (WidgetTester tester) async {
        final _Rig rig = await _openRecorder(
          tester,
          leave.kind,
          refusals: 1,
          phone: leave.exit == _Exit.backGesture,
        );
        await _recordAndKeep(tester, rig);
        expect(find.text(recorderTitleFailedMessage), findsOneWidget);
        expect(rig.journal.titleUpdates, isEmpty);

        await _leaveNameStep(tester, leave.exit);

        expect(rig.journal.titleUpdates, <({String id, String? title})>[
          (id: _entryId, title: _suggested),
        ]);
        expect(rig.sheet, findsNothing);
        expect(rig.results, <String?>[_entryId]);
        expect(find.text(rig.savedToast), findsOneWidget);
        expect(rig.service.requests, hasLength(1));
      },
    );

    _recorderTest(
      '${leave.kind.name}: ${leave.exit.name} keeps the name step open while '
      'the grey name still cannot be saved',
      (WidgetTester tester) async {
        final _Rig rig = await _openRecorder(
          tester,
          leave.kind,
          refusals: 2,
          phone: leave.exit == _Exit.backGesture,
        );
        await _recordAndKeep(tester, rig);

        await _leaveNameStep(tester, leave.exit);

        expect(rig.journal.attempts, 2);
        expect(rig.journal.titleUpdates, isEmpty);
        expect(rig.sheet, findsOneWidget);
        expect(find.text(recorderTitleFailedMessage), findsOneWidget);
        expect(find.text(rig.savedToast), findsNothing);
        expect(rig.results, isEmpty);
        expect(rig.service.requests, hasLength(1));

        await _leaveNameStep(tester, leave.exit);

        expect(rig.journal.titleUpdates, <({String id, String? title})>[
          (id: _entryId, title: _suggested),
        ]);
        expect(rig.sheet, findsNothing);
        expect(rig.results, <String?>[_entryId]);
      },
    );
  }
}
