import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/capture/audio/hearing_status_line.dart';
import 'package:field_notes/features/capture/audio/microphone_glyph.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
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
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart' show FakeJournalRepository;
import '../../sound/support/fake_sound_player.dart';
import '../voice/voice_test_support.dart'
    show FakeCaptureService, FakeVoiceRecorder, startVoiceTake;

const Size _desktop = Size(1200, 760);
const Duration _fade = Duration(milliseconds: 300);
const Duration _beforeFade = Duration(milliseconds: 400);
const String _date = '2026-12-14';
const String _openLabel = 'open';
const String _keptEntryId = 'entry-1';

typedef _Look = ({
  StagePhase phase,
  Duration elapsed,
  MicrophoneHearing hearing,
});

class _Calls {
  int starts = 0;
}

VoiceRecorderPhase _voicePhase(StagePhase phase) => VoiceRecorderPhase.values
    .firstWhere((VoiceRecorderPhase voice) => voice.stage == phase);

VideoRecorderPhase _videoPhase(StagePhase phase) => switch (phase) {
  StagePhase.idle => VideoRecorderPhase.idle,
  StagePhase.breathing => VideoRecorderPhase.breathing,
  StagePhase.recording => VideoRecorderPhase.recording,
  StagePhase.paused => VideoRecorderPhase.paused,
  StagePhase.saving => VideoRecorderPhase.saving,
  StagePhase.kept => VideoRecorderPhase.kept,
};

Future<ValueNotifier<_Look>> _pumpSheet(
  WidgetTester tester,
  _Look look, {
  bool video = false,
  _Calls? calls,
}) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ValueNotifier<_Look> state = ValueNotifier<_Look>(look);
  addTearDown(state.dispose);
  final _Calls counted = calls ?? _Calls();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        reflectionPromptsEnabledProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: ValueListenableBuilder<_Look>(
            valueListenable: state,
            builder: (BuildContext context, _Look now, Widget? _) => video
                ? VideoRecorderSheet(
                    phase: _videoPhase(now.phase),
                    elapsed: now.elapsed,
                    hearing: now.hearing,
                    onStart: () => counted.starts++,
                    onStop: () {},
                    onLeave: () {},
                  )
                : VoiceRecorderSheet(
                    phase: _voicePhase(now.phase),
                    elapsed: now.elapsed,
                    hearing: now.hearing,
                    onStart: () => counted.starts++,
                    onStop: () {},
                    onCancel: () {},
                    onPause: () {},
                    onDiscard: () {},
                  ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return state;
}

Future<void> _show(
  WidgetTester tester,
  ValueNotifier<_Look> state, {
  StagePhase? phase,
  Duration? elapsed,
  MicrophoneHearing? hearing,
}) async {
  final _Look was = state.value;
  state.value = (
    phase: phase ?? was.phase,
    elapsed: elapsed ?? was.elapsed,
    hearing: hearing ?? was.hearing,
  );
  await tester.pump();
}

RecorderInks _inks(WidgetTester tester) =>
    RecorderInks.of(tester.element(find.byKey(hearingStatusLineKey)));

Color? _inkOf(WidgetTester tester, String message) =>
    tester.widget<Text>(find.text(message)).style?.color;

void _expectLine(
  WidgetTester tester,
  String message,
  Color Function(RecorderInks inks) ink, {
  required bool pointer,
}) {
  expect(find.text(message), findsOneWidget);
  expect(_inkOf(tester, message), ink(_inks(tester)));
  final Finder line = find.byKey(hearingStatusLineKey);
  expect(
    find.descendant(of: line, matching: find.byType(MicrophoneGlyph)),
    pointer ? findsOneWidget : findsNothing,
  );
  expect(
    find.descendant(of: line, matching: find.byKey(hearingPointerKey)),
    pointer ? findsOneWidget : findsNothing,
  );
}

Color _status(RecorderInks inks) => inks.status;

Color _error(RecorderInks inks) => inks.error;

double _fadeOf(WidgetTester tester, Finder finder) {
  double product = 1;
  final Element element = tester.element(finder);
  double own(Widget widget) => switch (widget) {
    Opacity(:final double opacity) => opacity,
    FadeTransition(:final Animation<double> opacity) => opacity.value,
    _ => 1,
  };
  product *= own(element.widget);
  element.visitAncestorElements((Element ancestor) {
    product *= own(ancestor.widget);
    return true;
  });
  return product;
}

class _LettingGoJournal extends FakeJournalRepository {
  final List<String> softDeleted = <String>[];
  final List<({String id, String? title})> titles =
      <({String id, String? title})>[];

  @override
  Future<void> softDeleteEntry(String id) async => softDeleted.add(id);

  @override
  Future<void> setEntryTitle(String entryId, String? title) async =>
      titles.add((id: entryId, title: title));
}

class _ComposerRig {
  final _LettingGoJournal journal = _LettingGoJournal();
  final FakeVoiceRecorder voice = FakeVoiceRecorder()
    ..hearingNow = MicrophoneHearing.listening
    ..elapsed = const Duration(seconds: 48);
  final List<String?> results = <String?>[];
}

Future<_ComposerRig> _keepTake(
  WidgetTester tester, {
  required bool heardSound,
}) async {
  tester.view.physicalSize = _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final _ComposerRig rig = _ComposerRig();
  await tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        journalRepositoryProvider.overrideWithValue(rig.journal),
        captureServiceProvider.overrideWith((Ref ref) => FakeCaptureService()),
        voiceRecorderProvider.overrideWith((Ref ref) => rig.voice),
        todayClockProvider.overrideWithValue(
          () => DateTime(2026, 12, 14, 19, 30),
        ),
        soundPlayerProvider.overrideWithValue(FakeSoundPlayer()),
        soundEnabledProvider.overrideWithValue(true),
        reflectionPromptsEnabledProvider.overrideWithValue(false),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: TargetPlatform.macOS),
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () async =>
                  rig.results.add(await showVoiceComposer(context, _date)),
              child: const Text(_openLabel),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text(_openLabel));
  await _settle(tester);
  await startVoiceTake(tester);
  await _settle(tester);
  if (heardSound) {
    for (final MicrophoneHearing next in const <MicrophoneHearing>[
      MicrophoneHearing.hearing,
      MicrophoneHearing.lost,
      MicrophoneHearing.hearing,
    ]) {
      rig.voice.hearingNow = next;
      rig.voice.hearings.add(next);
      await tester.pump();
    }
  }
  await tester.tap(find.byKey(voiceSavePillKey));
  await _settle(tester);
  return rig;
}

void _composerTest(String description, WidgetTesterCallback body) {
  testWidgets(description, (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await body(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

Future<void> _settle(WidgetTester tester) async {
  for (int step = 0; step < 20; step += 1) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('ready and quiet shows the ready line and keeps record enabled', (
    WidgetTester tester,
  ) async {
    final _Calls calls = _Calls();
    await _pumpSheet(tester, (
      phase: StagePhase.idle,
      elapsed: Duration.zero,
      hearing: MicrophoneHearing.listening,
    ), calls: calls);

    expect(find.text(stageIdleStatus), findsOneWidget);
    expect(find.byKey(hearingStatusLineKey), findsNothing);
    final VoiceRecorderSheet sheet = tester.widget<VoiceRecorderSheet>(
      find.byType(VoiceRecorderSheet),
    );
    expect(sheet.phase, VoiceRecorderPhase.idle);
    await tester.tap(find.byKey(voiceRecordButtonKey));
    await tester.pump();
    expect(calls.starts, 1);
  });

  testWidgets(
    'a take that has heard you keeps the listening line through any quiet',
    (WidgetTester tester) async {
      await _pumpSheet(tester, (
        phase: StagePhase.recording,
        elapsed: const Duration(minutes: 2),
        hearing: MicrophoneHearing.hearing,
      ));

      expect(find.text(stageRecordingStatus), findsOneWidget);
      expect(find.byKey(hearingStatusLineKey), findsNothing);
    },
  );

  testWidgets(
    'a take with nothing heard for 15 seconds shows the nothing-heard line in neutral ink',
    (WidgetTester tester) async {
      final ValueNotifier<_Look> state = await _pumpSheet(tester, (
        phase: StagePhase.recording,
        elapsed: const Duration(seconds: 14),
        hearing: MicrophoneHearing.listening,
      ));
      expect(find.byKey(hearingStatusLineKey), findsNothing);
      expect(find.text(stageRecordingStatus), findsOneWidget);

      await _show(tester, state, elapsed: const Duration(seconds: 15));

      _expectLine(tester, nothingHeardMessage, _status, pointer: true);
      expect(find.bySemanticsLabel(nothingHeardMessage), findsOneWidget);
      expect(find.text(stageRecordingStatus), findsNothing);
      expect(find.byKey(recorderTimerKey), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(recorderTimerKey)).dy,
        greaterThan(tester.getBottomLeft(find.text(nothingHeardMessage)).dy),
      );
    },
  );

  testWidgets('the nothing-heard line clears at the first sound', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<_Look> state = await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 20),
      hearing: MicrophoneHearing.listening,
    ));
    expect(find.text(nothingHeardMessage), findsOneWidget);

    await _show(tester, state, hearing: MicrophoneHearing.hearing);

    expect(find.text(nothingHeardMessage), findsNothing);
    expect(find.text(stageRecordingStatus), findsOneWidget);
  });

  testWidgets(
    'an unplugged microphone shows the unplugged line in accent ink',
    (WidgetTester tester) async {
      final ValueNotifier<_Look> state = await _pumpSheet(tester, (
        phase: StagePhase.recording,
        elapsed: const Duration(seconds: 30),
        hearing: MicrophoneHearing.hearing,
      ));

      await _show(tester, state, hearing: MicrophoneHearing.unplugged);
      await tester.pump(const Duration(seconds: 1));

      _expectLine(tester, unpluggedMessage, _error, pointer: true);
      expect(find.byKey(recorderTimerKey), findsOneWidget);
    },
  );

  testWidgets('a muted microphone shows the muted line in accent ink', (
    WidgetTester tester,
  ) async {
    await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 30),
      hearing: MicrophoneHearing.muted,
    ));

    _expectLine(tester, mutedMessage, _error, pointer: false);
  });

  testWidgets('sound stopping shows the stopped line in accent ink', (
    WidgetTester tester,
  ) async {
    await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 30),
      hearing: MicrophoneHearing.lost,
    ));
    await tester.pump(const Duration(seconds: 1));

    _expectLine(tester, soundStoppedMessage, _error, pointer: true);
  });

  testWidgets(
    'sound returning after a fault says it is back for three seconds',
    (WidgetTester tester) async {
      final ValueNotifier<_Look> state = await _pumpSheet(tester, (
        phase: StagePhase.recording,
        elapsed: const Duration(seconds: 30),
        hearing: MicrophoneHearing.unplugged,
      ));

      await _show(tester, state, hearing: MicrophoneHearing.hearing);
      await tester.pump(const Duration(milliseconds: 2900));
      _expectLine(tester, soundBackMessage, _status, pointer: false);

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(soundBackMessage), findsNothing);
      expect(find.text(stageRecordingStatus), findsOneWidget);
    },
  );

  testWidgets('the video recorder shows the same lines', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<_Look> state = await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 15),
      hearing: MicrophoneHearing.listening,
    ), video: true);
    _expectLine(tester, nothingHeardMessage, _status, pointer: true);

    await _show(tester, state, hearing: MicrophoneHearing.unplugged);
    _expectLine(tester, unpluggedMessage, _error, pointer: true);

    await _show(tester, state, hearing: MicrophoneHearing.muted);
    _expectLine(tester, mutedMessage, _error, pointer: false);

    await _show(tester, state, hearing: MicrophoneHearing.hearing);
    _expectLine(tester, soundBackMessage, _status, pointer: false);
    await tester.pump(soundBackFor);
    expect(find.byKey(hearingStatusLineKey), findsNothing);
  });

  testWidgets('quiet keeps the faded controls faded during a take', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<_Look> state = await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 30),
      hearing: MicrophoneHearing.hearing,
    ));
    await tester.pump(recorderChromeHold + _beforeFade);
    await tester.pump(_fade);
    expect(_fadeOf(tester, find.byKey(voiceSavePillKey)), 0);

    await _show(tester, state, hearing: MicrophoneHearing.listening);
    for (int second = 0; second < 30; second += 1) {
      await tester.pump(const Duration(seconds: 1));
      expect(_fadeOf(tester, find.byKey(voiceSavePillKey)), 0);
    }
  }, semanticsEnabled: false);

  testWidgets('a real fault brings the controls back', (
    WidgetTester tester,
  ) async {
    final ValueNotifier<_Look> state = await _pumpSheet(tester, (
      phase: StagePhase.recording,
      elapsed: const Duration(seconds: 30),
      hearing: MicrophoneHearing.hearing,
    ));
    await tester.pump(recorderChromeHold + _beforeFade);
    await tester.pump(_fade);
    await _show(tester, state, hearing: MicrophoneHearing.listening);
    expect(_fadeOf(tester, find.byKey(voiceSavePillKey)), 0);

    await _show(tester, state, hearing: MicrophoneHearing.unplugged);
    await tester.pump(const Duration(seconds: 1));

    expect(_fadeOf(tester, find.byKey(voiceSavePillKey)), 1);
  }, semanticsEnabled: false);

  testWidgets('quiet never disables the record control', (
    WidgetTester tester,
  ) async {
    final _Calls calls = _Calls();
    await _pumpSheet(tester, (
      phase: StagePhase.idle,
      elapsed: Duration.zero,
      hearing: MicrophoneHearing.listening,
    ), calls: calls);
    await tester.pump(const Duration(seconds: 30));

    await tester.tap(find.byKey(voiceRecordButtonKey));
    await tester.pump();

    expect(calls.starts, 1);
  });

  _composerTest(
    'a take that heard nothing shows the no-sound note with Let it go and Save anyway',
    (WidgetTester tester) async {
      await _keepTake(tester, heardSound: false);

      expect(find.text(stageKeptStatus), findsOneWidget);
      _expectLine(tester, noSoundMessage, _error, pointer: true);
      expect(
        find.descendant(
          of: find.byKey(recorderNameLetGoKey),
          matching: find.text(letGoConfirmLabel),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(recorderNameSaveKey),
          matching: find.text(recorderNameSaveAnywayLabel),
        ),
        findsOneWidget,
      );
    },
  );

  _composerTest('a take that heard sound shows no note', (
    WidgetTester tester,
  ) async {
    await _keepTake(tester, heardSound: true);

    expect(find.text(stageKeptStatus), findsOneWidget);
    expect(find.text(noSoundMessage), findsNothing);
    expect(find.byKey(recorderNameLetGoKey), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(recorderNameSaveKey),
        matching: find.text(recorderNameSaveLabel),
      ),
      findsOneWidget,
    );
  });

  _composerTest('Save anyway keeps the take and Let it go lets it go', (
    WidgetTester tester,
  ) async {
    final _ComposerRig saving = await _keepTake(tester, heardSound: false);
    await tester.enterText(find.byKey(recorderNameFieldKey), 'Quiet walk');
    await tester.tap(find.byKey(recorderNameSaveKey));
    await _settle(tester);

    expect(saving.journal.softDeleted, isEmpty);
    expect(saving.journal.titles.last, (id: _keptEntryId, title: 'Quiet walk'));
    expect(saving.results, <String?>[_keptEntryId]);
    expect(find.byType(VoiceRecorderSheet), findsNothing);

    final _ComposerRig lettingGo = await _keepTake(tester, heardSound: false);
    await tester.tap(find.byKey(recorderNameLetGoKey));
    await _settle(tester);

    expect(lettingGo.journal.softDeleted, <String>[_keptEntryId]);
    expect(lettingGo.results, <String?>[null]);
    expect(find.byType(VoiceRecorderSheet), findsNothing);
  });
}
