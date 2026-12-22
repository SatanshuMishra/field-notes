import 'dart:async';
import 'dart:io';

import 'package:field_notes/data/media/device_storage.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'quiet_watch.dart';
import 'recording_space.dart';

const Duration freeSpaceCheckEvery = Duration(seconds: 30);

enum TakePauseReason { nothingHeard, microphoneStopped, outOfSpace }

sealed class TakeNotice {
  const TakeNotice();
}

final class TakeQuietNote extends TakeNotice {
  const TakeQuietNote();

  @override
  bool operator ==(Object other) => other is TakeQuietNote;

  @override
  int get hashCode => (TakeQuietNote).hashCode;

  @override
  String toString() => 'TakeQuietNote()';
}

final class TakeQuietCountdown extends TakeNotice {
  const TakeQuietCountdown({required this.secondsLeft});

  final int secondsLeft;

  @override
  bool operator ==(Object other) =>
      other is TakeQuietCountdown && other.secondsLeft == secondsLeft;

  @override
  int get hashCode => Object.hash(TakeQuietCountdown, secondsLeft);

  @override
  String toString() => 'TakeQuietCountdown(secondsLeft: $secondsLeft)';
}

final class TakeMicrophoneWarning extends TakeNotice {
  const TakeMicrophoneWarning({required this.hearing});

  final MicrophoneHearing hearing;

  @override
  bool operator ==(Object other) =>
      other is TakeMicrophoneWarning && other.hearing == hearing;

  @override
  int get hashCode => Object.hash(TakeMicrophoneWarning, hearing);

  @override
  String toString() => 'TakeMicrophoneWarning(hearing: $hearing)';
}

final class TakeMicrophoneCountdown extends TakeNotice {
  const TakeMicrophoneCountdown({
    required this.hearing,
    required this.secondsLeft,
  });

  final MicrophoneHearing hearing;
  final int secondsLeft;

  @override
  bool operator ==(Object other) =>
      other is TakeMicrophoneCountdown &&
      other.hearing == hearing &&
      other.secondsLeft == secondsLeft;

  @override
  int get hashCode =>
      Object.hash(TakeMicrophoneCountdown, hearing, secondsLeft);

  @override
  String toString() =>
      'TakeMicrophoneCountdown(hearing: $hearing, secondsLeft: $secondsLeft)';
}

final class TakeSpaceNotice extends TakeNotice {
  const TakeSpaceNotice({required this.space});

  final LowSpace space;

  @override
  bool operator ==(Object other) =>
      other is TakeSpaceNotice && other.space == space;

  @override
  int get hashCode => Object.hash(TakeSpaceNotice, space);

  @override
  String toString() => 'TakeSpaceNotice(minutesLeft: ${space.minutesLeft})';
}

final class TakePaused extends TakeNotice {
  const TakePaused({required this.reason});

  final TakePauseReason reason;

  @override
  bool operator ==(Object other) =>
      other is TakePaused && other.reason == reason;

  @override
  int get hashCode => Object.hash(TakePaused, reason);

  @override
  String toString() => 'TakePaused(reason: $reason)';
}

enum _NoticeSource { space, microphone, quiet }

typedef _Candidate = ({
  Duration untilPause,
  _NoticeSource source,
  TakeNotice notice,
});

enum _TakeState { waiting, recording, paused, finished }

final class TakeWatch {
  TakeWatch({
    required this._elapsed,
    required this._levels,
    required this._hearing,
    required this._storage,
    required this._takeFolder,
    required this._bytesPerMinute,
    required this._pauseTake,
    this._temporaryFolder = getTemporaryDirectory,
  }) {
    if (_bytesPerMinute <= 0) {
      throw ArgumentError.value(
        _bytesPerMinute,
        'bytesPerMinute',
        'must be more than 0',
      );
    }
  }

  final Duration Function() _elapsed;
  final Stream<double> _levels;
  final Stream<MicrophoneHearing> _hearing;
  final DeviceStorage _storage;
  final Directory? _takeFolder;
  final int _bytesPerMinute;
  final VoidCallback _pauseTake;
  final Future<Directory> Function() _temporaryFolder;

  final ValueNotifier<TakeNotice?> _notice = ValueNotifier<TakeNotice?>(null);
  _TakeState _state = _TakeState.waiting;
  QuietWatch _quiet = QuietWatch.startedAt(Duration.zero);
  RecordingSpace? _space;
  Duration _nextSpaceCheckAt = Duration.zero;
  int _spaceCheckRound = 0;
  StreamSubscription<double>? _levelFeed;
  StreamSubscription<MicrophoneHearing>? _hearingFeed;

  ValueListenable<TakeNotice?> get notice => _notice;

  void start({required MicrophoneHearing hearingNow}) {
    _stopFeeds();
    final Duration at = _elapsed();
    _quiet = QuietWatch.startedAt(at).withHearing(hearingNow, at: at);
    _state = _TakeState.recording;
    _levelFeed = _levels.listen(_onLevel);
    _hearingFeed = _hearing.listen(_onHearing);
    _beginSpaceChecksAt(at);
    _judgeAt(at);
  }

  void tick() {
    if (_state != _TakeState.recording) {
      return;
    }
    final Duration at = _elapsed();
    if (at >= _nextSpaceCheckAt) {
      _checkSpaceAt(at);
    }
    _judgeAt(at);
  }

  void pause() {
    if (_state != _TakeState.recording) {
      return;
    }
    _state = _TakeState.paused;
    _spaceCheckRound += 1;
    _notice.value = null;
  }

  void resume() {
    if (_state != _TakeState.paused) {
      return;
    }
    final Duration at = _elapsed();
    _quiet = _quiet.resumedAt(at);
    _state = _TakeState.recording;
    _notice.value = null;
    _beginSpaceChecksAt(at);
    _judgeAt(at);
  }

  void finish() {
    _stopFeeds();
    _state = _TakeState.finished;
    _space = null;
    _spaceCheckRound += 1;
    _notice.value = null;
  }

  void dispose() {
    finish();
    _notice.dispose();
  }

  void _stopFeeds() {
    final StreamSubscription<double>? levelFeed = _levelFeed;
    final StreamSubscription<MicrophoneHearing>? hearingFeed = _hearingFeed;
    _levelFeed = null;
    _hearingFeed = null;
    unawaited(levelFeed?.cancel());
    unawaited(hearingFeed?.cancel());
  }

  void _onLevel(double level) {
    if (_state != _TakeState.recording) {
      return;
    }
    _quiet = _quiet.withLevel(level, at: _elapsed());
  }

  void _onHearing(MicrophoneHearing next) {
    final Duration at = _elapsed();
    _quiet = _quiet.withHearing(next, at: at);
    if (_state == _TakeState.recording) {
      _judgeAt(at);
    }
  }

  void _beginSpaceChecksAt(Duration at) {
    _space = null;
    _spaceCheckRound += 1;
    _checkSpaceAt(at);
  }

  void _checkSpaceAt(Duration at) {
    _nextSpaceCheckAt = at + freeSpaceCheckEvery;
    final int round = _spaceCheckRound;
    final int takeBytes =
        _bytesPerMinute * at.inMicroseconds ~/ Duration.microsecondsPerMinute;
    unawaited(
      _folder().then(_storage.freeBytes).then((int? freeBytes) {
        if (round != _spaceCheckRound || _state != _TakeState.recording) {
          return;
        }
        _space = recordingSpace(
          freeBytes: freeBytes,
          takeBytes: takeBytes,
          bytesPerMinute: _bytesPerMinute,
        );
        _judgeAt(_elapsed());
      }),
    );
  }

  Future<Directory> _folder() {
    final Directory? takeFolder = _takeFolder;
    return takeFolder == null
        ? _temporaryFolder()
        : Future<Directory>.value(takeFolder);
  }

  void _judgeAt(Duration at) {
    final List<_Candidate> candidates = <_Candidate>[
      ?_quietCandidate(_quiet.answerAt(at)),
      ?_spaceCandidate(_space),
    ]..sort(_mostUrgentFirst);
    final _Candidate? pause = candidates
        .where((_Candidate candidate) => candidate.notice is TakePaused)
        .firstOrNull;
    if (pause != null) {
      _pauseFor((pause.notice as TakePaused).reason);
      return;
    }
    _notice.value = candidates.firstOrNull?.notice;
  }

  void _pauseFor(TakePauseReason reason) {
    _state = _TakeState.paused;
    _spaceCheckRound += 1;
    _notice.value = TakePaused(reason: reason);
    _pauseTake();
  }

  static int _mostUrgentFirst(_Candidate a, _Candidate b) {
    final int byTime = a.untilPause.compareTo(b.untilPause);
    return byTime != 0 ? byTime : a.source.index.compareTo(b.source.index);
  }

  static _Candidate? _quietCandidate(QuietAnswer answer) => switch (answer) {
    NothingToShow() => null,
    StillRecording(:final Duration untilPause) => (
      untilPause: untilPause,
      source: _NoticeSource.quiet,
      notice: const TakeQuietNote(),
    ),
    final QuietCountdown countdown => (
      untilPause: countdown.untilPause,
      source: _NoticeSource.quiet,
      notice: TakeQuietCountdown(secondsLeft: countdown.secondsLeft),
    ),
    MicrophoneFaultNotice(
      :final MicrophoneHearing hearing,
      :final Duration untilPause,
    ) =>
      (
        untilPause: untilPause,
        source: _NoticeSource.microphone,
        notice: TakeMicrophoneWarning(hearing: hearing),
      ),
    final MicrophoneCountdown countdown => (
      untilPause: countdown.untilPause,
      source: _NoticeSource.microphone,
      notice: TakeMicrophoneCountdown(
        hearing: countdown.hearing,
        secondsLeft: countdown.secondsLeft,
      ),
    ),
    QuietPause(reason: QuietPauseReason.nothingHeard) => (
      untilPause: Duration.zero,
      source: _NoticeSource.quiet,
      notice: const TakePaused(reason: TakePauseReason.nothingHeard),
    ),
    QuietPause(reason: QuietPauseReason.microphoneStopped) => (
      untilPause: Duration.zero,
      source: _NoticeSource.microphone,
      notice: const TakePaused(reason: TakePauseReason.microphoneStopped),
    ),
  };

  static _Candidate? _spaceCandidate(RecordingSpace? space) => switch (space) {
    null => null,
    final LowSpace low => (
      untilPause: Duration(minutes: low.minutesLeft),
      source: _NoticeSource.space,
      notice: TakeSpaceNotice(space: low),
    ),
    PauseForSpace() => (
      untilPause: Duration.zero,
      source: _NoticeSource.space,
      notice: const TakePaused(reason: TakePauseReason.outOfSpace),
    ),
  };
}
