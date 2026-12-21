import 'package:field_notes/features/capture/audio/microphone_hearing.dart';

const double quietSoundLevel = 0.25;
const double quietSoundAboveBackground = 0.15;
const double quietLevelRoundingAllowance = 1e-9;
const Duration quietBackgroundWindow = Duration(seconds: 60);
const Duration quietBackgroundAverageSpan = Duration(seconds: 1);

const Duration quietFirstNoteAt = Duration(minutes: 5);
const Duration quietSecondNoteAt = Duration(minutes: 8);
const Duration quietNoteShowsFor = Duration(seconds: 20);
const Duration quietCountdownFrom = Duration(minutes: 9);
const Duration quietPauseAfter = Duration(minutes: 10);

const Duration microphoneFaultCountdownFrom = Duration(minutes: 1);
const Duration microphoneFaultPauseAfter = Duration(minutes: 2);

enum QuietPauseReason { nothingHeard, microphoneStopped }

sealed class QuietAnswer {
  const QuietAnswer({required this.untilPause});

  final Duration untilPause;
}

final class NothingToShow extends QuietAnswer {
  const NothingToShow({required super.untilPause});

  @override
  bool operator ==(Object other) =>
      other is NothingToShow && other.untilPause == untilPause;

  @override
  int get hashCode => Object.hash(NothingToShow, untilPause);

  @override
  String toString() => 'NothingToShow(untilPause: $untilPause)';
}

final class StillRecording extends QuietAnswer {
  const StillRecording({required super.untilPause});

  @override
  bool operator ==(Object other) =>
      other is StillRecording && other.untilPause == untilPause;

  @override
  int get hashCode => Object.hash(StillRecording, untilPause);

  @override
  String toString() => 'StillRecording(untilPause: $untilPause)';
}

final class QuietCountdown extends QuietAnswer {
  const QuietCountdown({required super.untilPause});

  int get secondsLeft => _wholeSecondsLeft(untilPause);

  @override
  bool operator ==(Object other) =>
      other is QuietCountdown && other.untilPause == untilPause;

  @override
  int get hashCode => Object.hash(QuietCountdown, untilPause);

  @override
  String toString() => 'QuietCountdown(secondsLeft: $secondsLeft)';
}

final class MicrophoneFaultNotice extends QuietAnswer {
  const MicrophoneFaultNotice({
    required this.hearing,
    required super.untilPause,
  });

  final MicrophoneHearing hearing;

  @override
  bool operator ==(Object other) =>
      other is MicrophoneFaultNotice &&
      other.hearing == hearing &&
      other.untilPause == untilPause;

  @override
  int get hashCode => Object.hash(MicrophoneFaultNotice, hearing, untilPause);

  @override
  String toString() =>
      'MicrophoneFaultNotice(hearing: $hearing, untilPause: $untilPause)';
}

final class MicrophoneCountdown extends QuietAnswer {
  const MicrophoneCountdown({required this.hearing, required super.untilPause});

  final MicrophoneHearing hearing;

  int get secondsLeft => _wholeSecondsLeft(untilPause);

  @override
  bool operator ==(Object other) =>
      other is MicrophoneCountdown &&
      other.hearing == hearing &&
      other.untilPause == untilPause;

  @override
  int get hashCode => Object.hash(MicrophoneCountdown, hearing, untilPause);

  @override
  String toString() =>
      'MicrophoneCountdown(hearing: $hearing, secondsLeft: $secondsLeft)';
}

final class QuietPause extends QuietAnswer {
  const QuietPause({required this.reason}) : super(untilPause: Duration.zero);

  final QuietPauseReason reason;

  @override
  bool operator ==(Object other) =>
      other is QuietPause && other.reason == reason;

  @override
  int get hashCode => Object.hash(QuietPause, reason);

  @override
  String toString() => 'QuietPause(reason: $reason)';
}

int _wholeSecondsLeft(Duration untilPause) =>
    (untilPause.inMicroseconds / Duration.microsecondsPerSecond).ceil();

final class _SecondAverage {
  const _SecondAverage({
    required this.span,
    required this.total,
    required this.count,
  });

  final int span;
  final double total;
  final int count;

  double get average => total / count;

  _SecondAverage including(double level) =>
      _SecondAverage(span: span, total: total + level, count: count + 1);
}

final class QuietWatch {
  const QuietWatch._({
    required this.hearing,
    required this._quietSince,
    required this._faultSince,
    required this._recentAverages,
  });

  factory QuietWatch.startedAt(Duration at) =>
      _freshAt(_recordingTime(at), MicrophoneHearing.opening);

  final MicrophoneHearing hearing;
  final Duration _quietSince;
  final Duration? _faultSince;
  final List<_SecondAverage> _recentAverages;

  QuietWatch withLevel(double level, {required Duration at}) {
    final Duration recordedAt = _recordingTime(at);
    if (!level.isFinite || level < 0 || level > 1) {
      throw ArgumentError.value(level, 'level', 'must be from 0 to 1');
    }
    if (hearing.isFault) {
      return this;
    }
    final List<_SecondAverage> averages = _averagesWith(level, recordedAt);
    return QuietWatch._(
      hearing: hearing,
      quietSince: _isSound(level, averages) ? recordedAt : _quietSince,
      faultSince: null,
      recentAverages: averages,
    );
  }

  QuietWatch withHearing(MicrophoneHearing next, {required Duration at}) {
    final Duration recordedAt = _recordingTime(at);
    return switch ((hearing.isFault, next.isFault)) {
      (false, true) => QuietWatch._(
        hearing: next,
        quietSince: _quietSince,
        faultSince: recordedAt,
        recentAverages: const <_SecondAverage>[],
      ),
      (true, true) => QuietWatch._(
        hearing: next,
        quietSince: _quietSince,
        faultSince: _faultSince,
        recentAverages: _recentAverages,
      ),
      (true, false) => _freshAt(recordedAt, next),
      (false, false) => QuietWatch._(
        hearing: next,
        quietSince: _quietSince,
        faultSince: null,
        recentAverages: _recentAverages,
      ),
    };
  }

  QuietWatch resumedAt(Duration at) => hearing.isFault
      ? QuietWatch._(
          hearing: hearing,
          quietSince: _recordingTime(at),
          faultSince: _recordingTime(at),
          recentAverages: const <_SecondAverage>[],
        )
      : _freshAt(_recordingTime(at), hearing);

  QuietAnswer answerAt(Duration at) {
    final Duration recordedAt = _recordingTime(at);
    final Duration? faultSince = _faultSince;
    if (faultSince != null) {
      return _faultAnswer(_lapse(faultSince, recordedAt));
    }
    return _quietAnswer(_lapse(_quietSince, recordedAt));
  }

  QuietAnswer _faultAnswer(Duration faultLasted) {
    final Duration untilPause = microphoneFaultPauseAfter - faultLasted;
    if (faultLasted >= microphoneFaultPauseAfter) {
      return const QuietPause(reason: QuietPauseReason.microphoneStopped);
    }
    if (faultLasted >= microphoneFaultCountdownFrom) {
      return MicrophoneCountdown(hearing: hearing, untilPause: untilPause);
    }
    return MicrophoneFaultNotice(hearing: hearing, untilPause: untilPause);
  }

  static QuietAnswer _quietAnswer(Duration quiet) {
    final Duration untilPause = quietPauseAfter - quiet;
    if (quiet >= quietPauseAfter) {
      return const QuietPause(reason: QuietPauseReason.nothingHeard);
    }
    if (quiet >= quietCountdownFrom) {
      return QuietCountdown(untilPause: untilPause);
    }
    if (_isNoteShowing(quiet, quietFirstNoteAt) ||
        _isNoteShowing(quiet, quietSecondNoteAt)) {
      return StillRecording(untilPause: untilPause);
    }
    return NothingToShow(untilPause: untilPause);
  }

  static bool _isNoteShowing(Duration quiet, Duration noteAt) =>
      quiet >= noteAt && quiet < noteAt + quietNoteShowsFor;

  List<_SecondAverage> _averagesWith(double level, Duration at) {
    final int span =
        at.inMicroseconds ~/ quietBackgroundAverageSpan.inMicroseconds;
    final int oldestSpanKept =
        span -
        quietBackgroundWindow.inMicroseconds ~/
            quietBackgroundAverageSpan.inMicroseconds +
        1;
    final List<_SecondAverage> kept = <_SecondAverage>[
      for (final _SecondAverage average in _recentAverages)
        if (average.span >= oldestSpanKept && average.span != span) average,
    ];
    final _SecondAverage current = _recentAverages
        .lastWhere(
          (_SecondAverage average) => average.span == span,
          orElse: () => _SecondAverage(span: span, total: 0, count: 0),
        )
        .including(level);
    return List<_SecondAverage>.unmodifiable(<_SecondAverage>[
      ...kept,
      current,
    ]);
  }

  static bool _isSound(double level, List<_SecondAverage> averages) {
    final double background = averages
        .map((_SecondAverage average) => average.average)
        .reduce((double lowest, double next) => next < lowest ? next : lowest);
    return level >= quietSoundLevel - quietLevelRoundingAllowance ||
        level - background >=
            quietSoundAboveBackground - quietLevelRoundingAllowance;
  }

  static QuietWatch _freshAt(Duration at, MicrophoneHearing hearing) =>
      QuietWatch._(
        hearing: hearing,
        quietSince: at,
        faultSince: null,
        recentAverages: const <_SecondAverage>[],
      );

  static Duration _lapse(Duration since, Duration at) =>
      at > since ? at - since : Duration.zero;

  static Duration _recordingTime(Duration at) {
    if (at.isNegative) {
      throw ArgumentError.value(at, 'at', 'must not be before the take began');
    }
    return at;
  }
}
