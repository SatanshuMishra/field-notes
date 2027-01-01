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

const String _date = '2026-09-28';
const String _openLabel = 'open';
const String _suggested = 'Friday evening';
const String _chime = 'sounds/chime.wav';
const Size _sidebarWindow = Size(1280, 800);
const Size _phoneWindow = Size(384, 832);
const Duration _step = Duration(milliseconds: 50);
const int _settleSteps = 20;
const int _keepPumpLimit = 40;

class _RefusingTitleJournal extends FakeJournalRepository {
  bool allowed = false;

  @override
  Future<void> setEntryTitle(String entryId, String? title) async {
    if (!allowed && title != _suggested) {
      throw StateError('title write refused');
    }
    return super.setEntryTitle(entryId, title);
  }
}

class _Rig {
  _Rig(this.kind, {FakeJournalRepository? journal})
    : journal = journal ?? FakeJournalRepository();

  final _Recorder kind;
  final FakeJournalRepository journal;
  final FakeCaptureService service = FakeCaptureService();
  final CameraOffVoiceRecorder voice = CameraOffVoiceRecorder();
  final FakeVideoRecorder video = FakeVideoRecorder(supportsPause: true);
  final FakeSoundPlayer sound = FakeSoundPlayer();
  final List<String?> results = <String?>[];

  String get toast =>
      kind == _Recorder.voice ? voiceSavedToastMessage : videoSavedToastMessage;

  Key get keepKey =>
      kind == _Recorder.voice ? voiceSavePillKey : videoSaveCircleKey;

  Finder get sheet => kind == _Recorder.voice
      ? find.byType(VoiceRecorderSheet)
      : find.byType(VideoRecorderSheet);

  StagePhase stage(WidgetTester tester) => kind == _Recorder.voice
      ? tester
            .widget<VoiceRecorderSheet>(find.byType(VoiceRecorderSheet))
            .phase
            .stage
      : tester
            .widget<VideoRecorderSheet>(find.byType(VideoRecorderSheet))
            .phase
            .stage;

  String? titleOf(String entryId) {
    String? title;
    for (final ({String id, String? title}) update in journal.titleUpdates) {
      if (update.id == entryId) {
        title = update.title;
      }
    }
    return title;
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < _settleSteps; i++) {
    await tester.pump(_step);
  }
}

Future<_Rig> _open(
  WidgetTester tester,
  _Recorder kind, {
  FakeJournalRepository? journal,
  bool sound = true,
  bool phone = false,
}) async {
  final TargetPlatform platform = phone
      ? TargetPlatform.android
      : TargetPlatform.macOS;
  debugDefaultTargetPlatformOverride = platform;
  tester.view.physicalSize = phone ? _phoneWindow : _sidebarWindow;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _Rig rig = _Rig(kind, journal: journal);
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
        soundEnabledProvider.overrideWithValue(sound),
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
  await _reopen(tester);
  return rig;
}

Future<void> _reopen(WidgetTester tester) async {
  await tester.tap(find.text(_openLabel));
  await tester.pump();
  await _settle(tester);
}

Future<void> _startTake(WidgetTester tester, _Rig rig) async {
  if (rig.kind == _Recorder.voice) {
    await startVoiceTake(tester);
    return;
  }
  await tester.tap(find.byKey(videoShutterKey));
  await tester.pump();
  await tester.tap(find.byKey(videoShutterKey));
  await tester.pump();
  await _settle(tester);
}

Future<void> _keep(WidgetTester tester, _Rig rig) async {
  await tester.tap(find.byKey(rig.keepKey));
  await tester.pump();
  await _settle(tester);
}

TextField _nameField(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(recorderNameFieldKey));

Future<void> _saveName(WidgetTester tester) async {
  await tester.tap(find.byKey(recorderNameSaveKey));
  await tester.pump();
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

void _expectClosed(_Rig rig) {
  expect(rig.sheet, findsNothing);
}

void main() {
  for (final _Recorder kind in _Recorder.values) {
    _recorderTest(
      '${kind.name}: Keep saves the take at once and keeps it as the suggested name',
      (WidgetTester tester) async {
        final _Rig rig = await _open(tester, kind);
        await _startTake(tester, rig);
        await _keep(tester, rig);

        expect(rig.service.requests, hasLength(1));
        expect(rig.titleOf('entry-1'), _suggested);
        expect(rig.stage(tester), StagePhase.kept);
        expect(find.text('Kept as'), findsOneWidget);
        final TextField field = _nameField(tester);
        expect(field.focusNode!.hasFocus, isTrue);
        expect(field.controller!.text, isEmpty);
        expect(field.decoration!.hintText, _suggested);
        expect(
          find.descendant(
            of: find.byKey(recorderNameSaveKey),
            matching: find.text('Save'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(rig.keepKey), findsNothing);
      },
    );

    _recorderTest(
      '${kind.name}: the recorder shows no title field while recording',
      (WidgetTester tester) async {
        final _Rig rig = await _open(tester, kind);
        await _startTake(tester, rig);
        expect(rig.stage(tester), StagePhase.recording);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Add a title'), findsNothing);

        if (kind == _Recorder.voice) {
          await tester.tap(find.byKey(voiceRecordButtonKey));
          await tester.pump();
          await _settle(tester);
          expect(rig.stage(tester), StagePhase.paused);
          expect(find.byType(TextField), findsNothing);
          expect(find.text('Add a title'), findsNothing);
        }
      },
    );

    _recorderTest(
      '${kind.name}: a typed name replaces the grey one and Save keeps it',
      (WidgetTester tester) async {
        final _Rig rig = await _open(tester, kind);
        await _startTake(tester, rig);
        await _keep(tester, rig);
        await tester.enterText(
          find.byKey(recorderNameFieldKey),
          'Walk by the river',
        );
        await tester.pump();
        expect(_nameField(tester).controller!.text, 'Walk by the river');

        await _saveName(tester);

        expect(rig.titleOf('entry-1'), 'Walk by the river');
        _expectClosed(rig);
        expect(rig.results, <String?>['entry-1']);
        expect(find.text(rig.toast), findsOneWidget);
        expect(find.text('Add a title'), findsNothing);
      },
    );

    _recorderTest('${kind.name}: keeping a take plays the chime once', (
      WidgetTester tester,
    ) async {
      final _Rig rig = await _open(tester, kind);
      await _startTake(tester, rig);
      await _keep(tester, rig);
      expect(rig.sound.played, <String>[_chime]);

      await _saveName(tester);
      expect(rig.sound.played, <String>[_chime]);
    });
  }

  _recorderTest('voice: Keep closes the microphone before the name is typed', (
    WidgetTester tester,
  ) async {
    final _Rig rig = await _open(tester, _Recorder.voice);
    await _startTake(tester, rig);
    await _keep(tester, rig);

    expect(rig.stage(tester), StagePhase.kept);
    expect(_nameField(tester).controller!.text, isEmpty);
    expect(rig.voice.closeCalls, greaterThanOrEqualTo(1));
  });

  _recorderTest(
    'voice: the comets on screen at Keep settle in the kept stage',
    (WidgetTester tester) async {
      final _Rig rig = await _open(tester, _Recorder.voice);
      await _startTake(tester, rig);
      final VoiceLevelFieldState before = tester.state<VoiceLevelFieldState>(
        find.byType(VoiceLevelField),
      );

      await tester.tap(find.byKey(voiceSavePillKey));
      int pumps = 0;
      do {
        await tester.pump(_step);
        pumps++;
        expect(find.byType(VoiceLevelField), findsOneWidget);
      } while (rig.stage(tester) != StagePhase.kept && pumps < _keepPumpLimit);

      expect(rig.stage(tester), StagePhase.kept);
      expect(
        tester.state<VoiceLevelFieldState>(find.byType(VoiceLevelField)),
        same(before),
      );
    },
  );

  _recorderTest('voice: Enter and Cmd Return save the typed name', (
    WidgetTester tester,
  ) async {
    final _Rig rig = await _open(tester, _Recorder.voice);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    await tester.enterText(find.byKey(recorderNameFieldKey), 'River');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _settle(tester);
    _expectClosed(rig);

    await _reopen(tester);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    await tester.enterText(find.byKey(recorderNameFieldKey), 'Pond');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await _settle(tester);
    _expectClosed(rig);

    expect(rig.journal.titleUpdates, <({String id, String? title})>[
      (id: 'entry-1', title: _suggested),
      (id: 'entry-1', title: 'River'),
      (id: 'entry-1', title: _suggested),
      (id: 'entry-1', title: 'Pond'),
    ]);
    expect(rig.results, <String?>['entry-1', 'entry-1']);
  });

  for (final _Recorder kind in _Recorder.values) {
    _recorderTest('${kind.name}: Esc keeps the grey name', (
      WidgetTester tester,
    ) async {
      final _Rig rig = await _open(tester, kind);
      await _startTake(tester, rig);
      await _keep(tester, rig);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _settle(tester);

      _expectClosed(rig);
      expect(rig.service.requests, hasLength(1));
      expect(rig.journal.titleUpdates, <({String id, String? title})>[
        (id: 'entry-1', title: _suggested),
      ]);
    });
  }

  _recorderTest('voice: the back gesture keeps the grey name', (
    WidgetTester tester,
  ) async {
    final _Rig rig = await _open(tester, _Recorder.voice, phone: true);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    expect(rig.stage(tester), StagePhase.kept);

    await tester.binding.handlePopRoute();
    await _settle(tester);

    _expectClosed(rig);
    expect(rig.titleOf('entry-1'), _suggested);
  });

  _recorderTest('voice: a name of only spaces keeps the grey name', (
    WidgetTester tester,
  ) async {
    final _Rig rig = await _open(tester, _Recorder.voice);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    await tester.enterText(find.byKey(recorderNameFieldKey), '   ');
    await _saveName(tester);

    expect(rig.titleOf('entry-1'), _suggested);
    _expectClosed(rig);
  });

  _recorderTest('voice: a failed name save keeps the step open', (
    WidgetTester tester,
  ) async {
    final _RefusingTitleJournal journal = _RefusingTitleJournal();
    final _Rig rig = await _open(tester, _Recorder.voice, journal: journal);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    await tester.enterText(find.byKey(recorderNameFieldKey), 'River');
    await _saveName(tester);

    expect(rig.stage(tester), StagePhase.kept);
    expect(find.text(recorderTitleFailedMessage), findsOneWidget);
    expect(find.byKey(recorderNameSaveKey), findsOneWidget);

    journal.allowed = true;
    await _saveName(tester);

    expect(rig.titleOf('entry-1'), 'River');
    _expectClosed(rig);
  });

  _recorderTest('voice: with sound off keeping a take plays nothing', (
    WidgetTester tester,
  ) async {
    final _Rig rig = await _open(tester, _Recorder.voice, sound: false);
    await _startTake(tester, rig);
    await _keep(tester, rig);
    expect(rig.sound.played, isEmpty);

    await _saveName(tester);
    expect(rig.sound.played, isEmpty);
  });
}
