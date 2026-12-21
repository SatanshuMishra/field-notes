import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/data/media/media_work_budget.dart';
import 'package:field_notes/design/feedback/toast.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/services/sound_service.dart';
import 'package:field_notes/domain/settings/app_settings.dart';
import 'package:field_notes/domain/services/capture_service.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/capture_day_line.dart';
import 'package:field_notes/features/capture/core/capture_providers.dart';
import 'package:field_notes/features/capture/core/capture_route.dart';
import 'package:field_notes/features/capture/core/recording_space.dart';
import 'package:field_notes/features/capture/core/recording_wake_hold.dart';
import 'package:field_notes/features/capture/core/take_watch.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';
import 'package:field_notes/features/entry_cards/compact/log_preview.dart'
    show suggestedLogName;
import 'package:field_notes/features/sound/sound_providers.dart';
import 'package:field_notes/features/today/today_date.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:field_notes/state/settings_providers.dart';

import 'follows_chosen_input.dart';
import 'voice_peak_sampler.dart';
import 'voice_recorder.dart';
import 'voice_recorder_provider.dart';
import 'voice_recorder_sheet.dart';

const String unexpectedVoiceSaveMessage =
    'Could not save your recording. Please try again.';

const String voiceSaveTimeoutMessage =
    'Saving took too long. Nothing was saved — please try again.';

const Duration voiceSaveTimeout = Duration(seconds: 20);

const Duration voiceElapsedTick = Duration(milliseconds: 250);

const String voiceLetGoToastMessage = 'Let go · nothing was saved';
const String voiceSavedToastMessage = 'Voice memo saved';
const String voiceRecorderBarrierLabel = 'Dismiss voice recorder';

const Key voiceDiscardConfirmKey = ValueKey<String>('voice-discard-confirm');

class VoiceComposerConnector extends ConsumerStatefulWidget {
  const VoiceComposerConnector({
    super.key,
    required this.date,
    this.saveTimeout = voiceSaveTimeout,
  });

  final String date;
  final Duration saveTimeout;

  @override
  ConsumerState<VoiceComposerConnector> createState() =>
      _VoiceComposerConnectorState();
}

class _VoiceComposerConnectorState
    extends ConsumerState<VoiceComposerConnector> {
  VoiceRecorderPhase _phase = VoiceRecorderPhase.idle;
  bool _asking = false;
  String? _errorMessage;
  Duration _elapsed = Duration.zero;
  Timer? _elapsedTicker;
  Timer? _breath;
  bool _pending = false;
  bool _closing = false;
  final TextEditingController _name = TextEditingController();
  String? _keptEntryId;
  String _suggestedName = '';
  bool _suggestedStored = false;
  bool _naming = false;
  bool _takeHeardSound = true;
  VoicePeakSampler? _sampler;
  StreamSubscription<double>? _levelFeed;
  TakeWatch? _takeWatch;
  late final Future<Directory> _takeFolder = _findTakeFolder();
  late final RecordingWakeHold _wakeHold;

  late final VoiceRecorder _recorder;

  @override
  void initState() {
    super.initState();
    dismissTransientToast();
    _recorder = ref.read(voiceRecorderProvider);
    _wakeHold = RecordingWakeHold(ref.read(stayAwakeProvider));
    if (_recorder is FollowsChosenInput) {
      ref.listenManual<AsyncValue<AppSettings>>(
        appSettingsProvider,
        _onSettingsChanged,
      );
    }
    unawaited(_recorder.open().catchError((Object _) {}));
  }

  void _onSettingsChanged(
    AsyncValue<AppSettings>? previous,
    AsyncValue<AppSettings> next,
  ) {
    final AppSettings? before = previous?.value;
    final AppSettings? after = next.value;
    final FollowsChosenInput? recorder = switch (_recorder) {
      final FollowsChosenInput follower => follower,
      _ => null,
    };
    if (recorder == null ||
        before == null ||
        after == null ||
        before.audioInputId == after.audioInputId ||
        _closing ||
        _phase != VoiceRecorderPhase.idle) {
      return;
    }
    unawaited(recorder.followChosenInput().catchError((Object _) {}));
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _wakeHold.update(
      live: !_closing && _keptEntryId == null && _phase.stage.holdsDeviceAwake,
    );
  }

  @override
  void dispose() {
    _stopTicker();
    _cancelBreath();
    _stopFeedingSampler();
    _endTakeWatch();
    _wakeHold.dispose();
    if (!_closing && _phase.isTaking) {
      unawaited(_recorder.cancel().catchError((Object _) {}));
    }
    unawaited(_recorder.close().catchError((Object _) {}));
    _name.dispose();
    super.dispose();
  }

  void _startTicker() {
    _elapsedTicker?.cancel();
    _elapsedTicker = Timer.periodic(voiceElapsedTick, (Timer _) {
      if (!mounted) {
        return;
      }
      setState(() => _elapsed = _recorder.elapsed);
      _takeWatch?.tick();
    });
  }

  Future<Directory> _findTakeFolder() async {
    try {
      return await getTemporaryDirectory();
    } on MissingPluginException catch (error) {
      debugPrint('Voice take folder unknown, using system temp: $error');
      return Directory.systemTemp;
    } on PlatformException catch (error) {
      debugPrint('Voice take folder unknown, using system temp: $error');
      return Directory.systemTemp;
    }
  }

  void _watchTake(VoiceRecorder recorder) {
    _endTakeWatch();
    final TakeWatch watch = TakeWatch(
      elapsed: () => recorder.elapsed,
      levels: recorder.level,
      hearing: recorder.hearing,
      storage: ref.read(deviceStorageProvider),
      takeFolder: null,
      bytesPerMinute: RecordingRate.voice.bytesPerMinute,
      pauseTake: _pauseForWatch,
      temporaryFolder: () => _takeFolder,
    );
    watch.notice.addListener(_onTakeNotice);
    _takeWatch = watch;
    watch.start(hearingNow: recorder.hearingNow);
  }

  void _endTakeWatch() {
    final TakeWatch? watch = _takeWatch;
    _takeWatch = null;
    if (watch == null) {
      return;
    }
    watch.notice.removeListener(_onTakeNotice);
    watch.dispose();
  }

  void _onTakeNotice() {
    if (mounted) {
      setState(() {});
    }
  }

  void _pauseForWatch() => unawaited(_pause());

  void _stopTicker() {
    _elapsedTicker?.cancel();
    _elapsedTicker = null;
  }

  void _cancelBreath() {
    _breath?.cancel();
    _breath = null;
  }

  void _feedSampler(VoiceRecorder recorder) {
    _stopFeedingSampler();
    final VoicePeakSampler? sampler = _sampler;
    if (sampler == null) {
      return;
    }
    _levelFeed = recorder.level.listen(
      (double level) => sampler.hear(level, recorder.elapsed),
    );
  }

  void _stopFeedingSampler() {
    unawaited(_levelFeed?.cancel());
    _levelFeed = null;
  }

  Future<void> _start() async {
    if (_closing || _asking || _pending) {
      return;
    }
    if (_phase == VoiceRecorderPhase.breathing) {
      await _record();
      return;
    }
    if (_phase != VoiceRecorderPhase.idle) {
      return;
    }
    setState(() => _errorMessage = null);
    final VoiceRecorder recorder = _recorder;
    _pending = true;
    try {
      final bool granted = await recorder.hasPermission();
      if (!mounted || _closing) {
        return;
      }
      if (!granted) {
        setState(() => _errorMessage = micPermissionMessage);
        return;
      }
      setState(() => _phase = VoiceRecorderPhase.breathing);
      _breath = Timer(stageBreathDuration, () => unawaited(_record()));
    } on VoiceRecorderException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _errorMessage = error.message);
    } finally {
      _pending = false;
    }
  }

  Future<void> _record() async {
    if (_closing || _pending || _phase != VoiceRecorderPhase.breathing) {
      return;
    }
    _cancelBreath();
    final VoiceRecorder recorder = _recorder;
    _pending = true;
    try {
      await recorder.start();
    } on VoiceRecorderException catch (error) {
      _pending = false;
      if (!mounted || _closing) {
        return;
      }
      setState(() {
        _phase = VoiceRecorderPhase.idle;
        _errorMessage = error.message;
      });
      return;
    }
    _pending = false;
    if (!mounted || _closing) {
      await recorder.cancel();
      return;
    }
    _sampler = VoicePeakSampler();
    _feedSampler(recorder);
    setState(() {
      _phase = VoiceRecorderPhase.recording;
      _elapsed = Duration.zero;
    });
    _watchTake(recorder);
    _startTicker();
  }

  Future<void> _pause() async {
    if (_pending || _phase != VoiceRecorderPhase.recording) {
      return;
    }
    final VoiceRecorder recorder = _recorder;
    _pending = true;
    try {
      await recorder.pause();
    } on VoiceRecorderException catch (error) {
      _pending = false;
      if (!mounted) {
        return;
      }
      setState(() => _errorMessage = error.message);
      return;
    }
    _pending = false;
    _stopTicker();
    _stopFeedingSampler();
    _takeWatch?.pause();
    if (!mounted) {
      return;
    }
    setState(() {
      _phase = VoiceRecorderPhase.paused;
      _elapsed = recorder.elapsed;
    });
  }

  Future<void> _resume() async {
    if (_pending || _closing || _phase != VoiceRecorderPhase.paused) {
      return;
    }
    final VoiceRecorder recorder = _recorder;
    _pending = true;
    try {
      await recorder.resume();
    } on VoiceRecorderException catch (error) {
      _pending = false;
      if (!mounted) {
        return;
      }
      setState(() => _errorMessage = error.message);
      return;
    }
    _pending = false;
    if (!mounted) {
      return;
    }
    _feedSampler(recorder);
    setState(() {
      _phase = VoiceRecorderPhase.recording;
      _errorMessage = null;
    });
    _takeWatch?.resume();
    _startTicker();
  }

  Future<void> _stop() async {
    if (_pending || _asking || _closing || !_phase.isTaking) {
      return;
    }
    final VoiceRecorderPhase previous = _phase;
    _stopTicker();
    _stopFeedingSampler();
    _takeWatch?.pause();
    setState(() {
      _phase = VoiceRecorderPhase.saving;
      _errorMessage = null;
    });
    final VoiceRecorder recorder = _recorder;
    _takeHeardSound = recorder.takeHeardSound;
    final Duration takeTimeout =
        widget.saveTimeout + mediaWorkBudget(recorder.elapsed);
    final Future<VoiceRecording> stopping = recorder.stop();
    final Future<String> saving = stopping.then(
      (VoiceRecording recording) => _capture(
        recorder,
        recording,
        _sampler?.finish(recorder.elapsed) ?? const <double>[],
      ),
    );
    saving.ignore();
    String? entryId;
    try {
      await stopping.timeout(takeTimeout);
      entryId = await saving.timeout(takeTimeout);
    } on TimeoutException {
      _failBackTo(previous, voiceSaveTimeoutMessage);
    } on VoiceRecorderException catch (error) {
      _failBackTo(previous, error.message);
    } on CaptureException catch (error) {
      _failBackTo(previous, error.message);
    } catch (error, stackTrace) {
      debugPrint('Voice save failed: $error\n$stackTrace');
      _failBackTo(previous, unexpectedVoiceSaveMessage);
    }
    if (entryId == null || !mounted) {
      return;
    }
    await _keep(entryId);
  }

  Future<void> _keep(String entryId) async {
    _endTakeWatch();
    _keptEntryId = entryId;
    _wakeHold.update(live: false);
    _elapsed = _recorder.elapsed;
    unawaited(
      _recorder.close().catchError(
        (Object error) => debugPrint('Voice microphone close failed: $error'),
      ),
    );
    unawaited(ref.read(soundServiceProvider).play(SoundCue.chime));
    final String suggested = suggestedLogName(ref.read(todayClockProvider)());
    final bool stored = await nameRecordedLog(
      ProviderScope.containerOf(context, listen: false),
      entryId: entryId,
      title: suggested,
      timeout: widget.saveTimeout,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _phase = VoiceRecorderPhase.kept;
      _suggestedName = suggested;
      _suggestedStored = stored;
      _errorMessage = stored ? null : recorderTitleFailedMessage;
    });
  }

  Future<void> _saveName() {
    final String typed = _name.text.trim();
    return _finishNaming(typedName: typed.isEmpty ? null : typed);
  }

  Future<void> _keepGreyName() => _finishNaming(typedName: null);

  Future<void> _finishNaming({required String? typedName}) async {
    final String? entryId = _keptEntryId;
    if (entryId == null ||
        _closing ||
        _naming ||
        _phase != VoiceRecorderPhase.kept) {
      return;
    }
    final String? title =
        typedName ?? (_suggestedStored ? null : _suggestedName);
    if (title != null) {
      setState(() {
        _naming = true;
        _errorMessage = null;
      });
      final bool stored = await nameRecordedLog(
        ProviderScope.containerOf(context, listen: false),
        entryId: entryId,
        title: title,
        timeout: widget.saveTimeout,
      );
      if (!mounted) {
        return;
      }
      if (!stored) {
        setState(() {
          _naming = false;
          _errorMessage = recorderTitleFailedMessage;
        });
        return;
      }
    }
    _finishKept(entryId);
  }

  Future<void> _letGoKept() async {
    final String? entryId = _keptEntryId;
    if (entryId == null ||
        _closing ||
        _naming ||
        _phase != VoiceRecorderPhase.kept) {
      return;
    }
    setState(() {
      _naming = true;
      _errorMessage = null;
    });
    final bool gone = await letGoKeptLog(
      ProviderScope.containerOf(context, listen: false),
      entryId: entryId,
      timeout: widget.saveTimeout,
    );
    if (!mounted) {
      return;
    }
    if (!gone) {
      setState(() {
        _naming = false;
        _errorMessage = recorderLetGoFailedMessage;
      });
      return;
    }
    _closing = true;
    closeImmersiveRecorder<String>(context, toast: voiceLetGoToastMessage);
  }

  void _finishKept(String entryId) {
    if (_closing) {
      return;
    }
    _closing = true;
    showRecorderKeptToast(context, message: voiceSavedToastMessage);
    Navigator.of(context).pop<String>(entryId);
  }

  Future<String> _capture(
    VoiceRecorder recorder,
    VoiceRecording recording,
    List<double> peaks,
  ) async {
    final CaptureService service = await ref.read(
      captureServiceProvider.future,
    );
    final CaptureResult result = await service.capture(
      VoiceCaptureRequest(
        date: widget.date,
        audio: recording.media,
        durationMs: recording.durationMs,
        peaks: peaks,
      ),
    );
    try {
      await recorder.releaseSaved(recording);
    } catch (error, stackTrace) {
      debugPrint('Voice capture release failed: $error\n$stackTrace');
    }
    return result.entry.id;
  }

  void _failBackTo(VoiceRecorderPhase phase, String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _phase = phase;
      _errorMessage = message;
    });
  }

  void _leave() {
    if (_closing || _asking || _phase == VoiceRecorderPhase.saving) {
      return;
    }
    if (_keptEntryId != null) {
      unawaited(_keepGreyName());
      return;
    }
    if (_phase.isTaking) {
      unawaited(_askToLetGo());
      return;
    }
    _closing = true;
    _wakeHold.update(live: false);
    _cancelBreath();
    _stopTicker();
    Navigator.of(context).pop();
  }

  void _escape() {
    if (_asking) {
      _keepGoing();
      return;
    }
    _leave();
  }

  Future<void> _askToLetGo() async {
    if (_closing || _asking || !_phase.isTaking) {
      return;
    }
    setState(() => _asking = true);
    if (_phase == VoiceRecorderPhase.recording) {
      await _pause();
    }
  }

  void _keepGoing() {
    if (_closing || !_asking) {
      return;
    }
    setState(() => _asking = false);
  }

  Future<void> _letGo() async {
    if (_closing) {
      return;
    }
    _closing = true;
    _wakeHold.update(live: false);
    _cancelBreath();
    _stopTicker();
    _stopFeedingSampler();
    _endTakeWatch();
    await _recorder.cancel();
    if (!mounted) {
      return;
    }
    closeImmersiveRecorder<String>(context, toast: voiceLetGoToastMessage);
  }

  void _onPopInvoked(bool didPop, Object? result) {
    if (didPop) {
      return;
    }
    _escape();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: StreamBuilder<MicrophoneHearing>(
        stream: _recorder.hearing,
        builder: _sheet,
      ),
    );
  }

  Widget _sheet(
    BuildContext context,
    AsyncSnapshot<MicrophoneHearing> snapshot,
  ) {
    return VoiceRecorderSheet(
      phase: _phase,
      asking: _asking,
      onStart: _start,
      onStop: _stop,
      onCancel: _leave,
      onPause: _pause,
      onResume: _resume,
      onDiscard: _askToLetGo,
      onDismiss: _escape,
      onKeepGoing: _keepGoing,
      onLetGo: _letGo,
      elapsed: _elapsed,
      errorMessage: _errorMessage,
      letGoKey: voiceDiscardConfirmKey,
      levels: _recorder.level,
      savingText: voiceSavingStatus,
      hearing: _recorder.hearingNow,
      notice: _takeWatch?.notice.value,
      kept: _keptName(),
      dayLine: _dayLine(),
    );
  }

  RecorderKeptName? _keptName() {
    if (_keptEntryId == null) {
      return null;
    }
    return RecorderKeptName(
      controller: _name,
      suggestedName: _suggestedName,
      day: parseDateKey(widget.date) ?? ref.read(todayClockProvider)(),
      onSave: () => unawaited(_saveName()),
      saving: _naming,
      silent: !_takeHeardSound,
      onLetGo: () => unawaited(_letGoKept()),
    );
  }

  CaptureDayLine? _dayLine() {
    final DateTime? day = parseDateKey(widget.date);
    if (day == null) {
      return null;
    }
    return captureDayLine(day: day, today: ref.watch(todayClockProvider)());
  }
}

Future<String?> showVoiceComposer(BuildContext context, String date) {
  return showImmersiveRecorder<String>(
    context,
    barrierLabel: voiceRecorderBarrierLabel,
    builder: (BuildContext context) => VoiceComposerConnector(date: date),
  );
}

final CaptureRoute voiceCaptureRoute = CaptureRoute(
  type: EntryType.voice,
  open: showVoiceComposer,
);
