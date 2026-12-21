import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/quiet_watch.dart';
import 'package:flutter_test/flutter_test.dart';

const Duration _levelStep = Duration(milliseconds: 50);

Duration _at(int minutes, [int seconds = 0, int milliseconds = 0]) =>
    Duration(minutes: minutes, seconds: seconds, milliseconds: milliseconds);

double _silence(Duration at) => 0;

final class _Recording {
  const _Recording(this.watch, this.answersEachSecond);

  final QuietWatch watch;
  final Map<Duration, QuietAnswer> answersEachSecond;
}

_Recording _record(
  QuietWatch watch, {
  required Duration from,
  required Duration until,
  double Function(Duration at) levelAt = _silence,
}) {
  final Map<Duration, QuietAnswer> answers = <Duration, QuietAnswer>{};
  QuietWatch current = watch;
  for (Duration at = from; at < until; at += _levelStep) {
    current = current.withLevel(levelAt(at), at: at);
    if (at.inMicroseconds % Duration.microsecondsPerSecond == 0) {
      answers[at] = current.answerAt(at);
    }
  }
  return _Recording(current, Map<Duration, QuietAnswer>.unmodifiable(answers));
}

QuietWatch _listeningTake() =>
    QuietWatch.startedAt(Duration.zero)
        .withHearing(MicrophoneHearing.listening, at: Duration.zero);

void main() {
  test('ten unbroken quiet minutes pause a take', () {
    final _Recording take = _record(
      _listeningTake(),
      from: Duration.zero,
      until: _at(10),
    );

    for (final MapEntry<Duration, QuietAnswer> entry
        in take.answersEachSecond.entries) {
      final Duration at = entry.key;
      final Duration untilPause = _at(10) - at;
      final bool noteShows =
          (at >= _at(5) && at < _at(5, 20)) ||
          (at >= _at(8) && at < _at(8, 20));
      final QuietAnswer expected = at >= _at(9)
          ? QuietCountdown(untilPause: untilPause)
          : noteShows
          ? StillRecording(untilPause: untilPause)
          : NothingToShow(untilPause: untilPause);
      expect(entry.value, expected, reason: 'at $at');
    }
    expect(take.answersEachSecond, hasLength(600));
    expect(take.watch.answerAt(_at(4, 59, 950)), isA<NothingToShow>());
    expect(take.watch.answerAt(_at(5, 19, 950)), isA<StillRecording>());
    expect(take.watch.answerAt(_at(5, 20)), isA<NothingToShow>());
    expect(take.watch.answerAt(_at(7, 59, 950)), isA<NothingToShow>());
    expect(take.watch.answerAt(_at(8, 20)), isA<NothingToShow>());
    expect(take.watch.answerAt(_at(8, 59, 950)), isA<NothingToShow>());
    expect((take.watch.answerAt(_at(9)) as QuietCountdown).secondsLeft, 60);
    expect((take.watch.answerAt(_at(9, 15)) as QuietCountdown).secondsLeft, 45);
    expect(
      (take.watch.answerAt(_at(9, 59, 950)) as QuietCountdown).secondsLeft,
      1,
    );
    expect(
      take.watch.answerAt(_at(10)),
      const QuietPause(reason: QuietPauseReason.nothingHeard),
    );
  });

  test('any sound starts the count again', () {
    double soundAtFourFiftyNineAndNineFiftyNine(Duration at) =>
        at == _at(4, 59) || at == _at(9, 59) ? 0.6 : 0;

    final _Recording beforeFirstSound = _record(
      _listeningTake(),
      from: Duration.zero,
      until: _at(4, 59),
    );
    final _Recording beforeSecondSound = _record(
      beforeFirstSound.watch,
      from: _at(4, 59),
      until: _at(9, 59),
      levelAt: soundAtFourFiftyNineAndNineFiftyNine,
    );
    expect(
      beforeSecondSound.answersEachSecond.values,
      everyElement(isA<NothingToShow>()),
    );
    expect(
      beforeSecondSound.watch.answerAt(_at(9, 59)),
      StillRecording(untilPause: _at(5)),
    );

    final QuietWatch afterSecondSound = beforeSecondSound.watch.withLevel(
      0.6,
      at: _at(9, 59),
    );
    expect(
      afterSecondSound.answerAt(_at(9, 59)),
      NothingToShow(untilPause: _at(10)),
    );

    final _Recording thenNone = _record(
      afterSecondSound,
      from: _at(9, 59, 50),
      until: _at(19, 59),
    );
    expect(
      thenNone.watch.answerAt(_at(19, 58, 950)),
      isA<QuietCountdown>().having(
        (QuietCountdown countdown) => countdown.secondsLeft,
        'secondsLeft',
        1,
      ),
    );
    expect(
      thenNone.answersEachSecond.values,
      everyElement(isNot(isA<QuietPause>())),
    );
    expect(
      thenNone.watch.answerAt(_at(19, 59)),
      const QuietPause(reason: QuietPauseReason.nothingHeard),
    );
  });

  test('a quiet voice counts as sound', () {
    double roomWithAVoiceEveryFourMinutes(Duration at) {
      final Duration intoFourMinutes = Duration(
        microseconds: at.inMicroseconds % _at(4).inMicroseconds,
      );
      final bool voiceSpeaks =
          at >= _at(4) && intoFourMinutes < const Duration(milliseconds: 500);
      return voiceSpeaks ? 0.21 : 0.05;
    }

    double rainOrMusic(Duration at) => 0.3;

    for (final double Function(Duration at) levelAt
        in <double Function(Duration at)>[
          roomWithAVoiceEveryFourMinutes,
          rainOrMusic,
        ]) {
      final _Recording take = _record(
        _listeningTake(),
        from: Duration.zero,
        until: _at(30),
        levelAt: levelAt,
      );

      expect(take.answersEachSecond, hasLength(1800));
      expect(take.answersEachSecond.values, everyElement(isA<NothingToShow>()));
      expect(take.watch.answerAt(_at(30)), isA<NothingToShow>());
    }
  });

  test('paused time does not count as quiet', () {
    final _Recording beforePause = _record(
      _listeningTake(),
      from: Duration.zero,
      until: _at(6),
    );
    expect(beforePause.watch.answerAt(_at(5)), isA<StillRecording>());

    final QuietWatch afterAnHourPaused = beforePause.watch.resumedAt(_at(6));
    expect(
      afterAnHourPaused.answerAt(_at(6)),
      NothingToShow(untilPause: _at(10)),
    );

    final _Recording afterPause = _record(
      afterAnHourPaused,
      from: _at(6),
      until: _at(11, 1),
    );
    final Iterable<QuietAnswer> beforeFiveMoreMinutes = afterPause
        .answersEachSecond
        .entries
        .where((MapEntry<Duration, QuietAnswer> entry) => entry.key < _at(11))
        .map((MapEntry<Duration, QuietAnswer> entry) => entry.value);
    expect(beforeFiveMoreMinutes, hasLength(300));
    expect(beforeFiveMoreMinutes, everyElement(isA<NothingToShow>()));
    expect(
      afterPause.answersEachSecond[_at(11)],
      StillRecording(untilPause: _at(5)),
    );
  });

  test('a dead microphone pauses after two minutes', () {
    for (final MicrophoneHearing fault in <MicrophoneHearing>[
      MicrophoneHearing.unplugged,
      MicrophoneHearing.muted,
      MicrophoneHearing.lost,
    ]) {
      final _Recording firstMinute = _record(
        _listeningTake(),
        from: Duration.zero,
        until: _at(1),
      );
      final QuietWatch faulted = firstMinute.watch.withHearing(
        fault,
        at: _at(1),
      );
      final _Recording duringFault = _record(
        faulted,
        from: _at(1),
        until: _at(3),
      );

      expect(
        duringFault.answersEachSecond[_at(1)],
        MicrophoneFaultNotice(hearing: fault, untilPause: _at(2)),
        reason: '$fault',
      );
      expect(
        duringFault.watch.answerAt(_at(1, 59, 950)),
        isA<MicrophoneFaultNotice>(),
        reason: '$fault',
      );
      expect(
        duringFault.answersEachSecond[_at(2)],
        MicrophoneCountdown(hearing: fault, untilPause: _at(1)),
        reason: '$fault',
      );
      expect(
        (duringFault.answersEachSecond[_at(2)]! as MicrophoneCountdown)
            .secondsLeft,
        60,
        reason: '$fault',
      );
      expect(
        (duringFault.watch.answerAt(
          _at(2, 59, 950),
        ) as MicrophoneCountdown).secondsLeft,
        1,
        reason: '$fault',
      );
      expect(
        duringFault.watch.answerAt(_at(3)),
        const QuietPause(reason: QuietPauseReason.microphoneStopped),
        reason: '$fault',
      );
    }
  });

  test('a microphone that comes back keeps the take running', () {
    final _Recording firstMinute = _record(
      _listeningTake(),
      from: Duration.zero,
      until: _at(1),
    );
    final _Recording unplugged = _record(
      firstMinute.watch.withHearing(MicrophoneHearing.unplugged, at: _at(1)),
      from: _at(1),
      until: _at(2, 30),
    );
    expect(
      unplugged.watch.answerAt(_at(2, 29, 950)),
      isA<MicrophoneCountdown>(),
    );

    final QuietWatch heardAgain = unplugged.watch.withHearing(
      MicrophoneHearing.hearing,
      at: _at(2, 30),
    );
    final _Recording afterComingBack = _record(
      heardAgain,
      from: _at(2, 30),
      until: _at(12, 30),
    );

    final Iterable<QuietAnswer> allAnswers = <QuietAnswer>[
      ...unplugged.answersEachSecond.values,
      ...afterComingBack.answersEachSecond.values,
    ];
    expect(allAnswers, everyElement(isNot(isA<QuietPause>())));
    expect(
      afterComingBack.answersEachSecond[_at(2, 30)],
      NothingToShow(untilPause: _at(10)),
    );
    expect(afterComingBack.answersEachSecond[_at(7, 29)], isA<NothingToShow>());
    expect(
      afterComingBack.answersEachSecond[_at(7, 30)],
      StillRecording(untilPause: _at(5)),
    );
    expect(
      afterComingBack.answersEachSecond[_at(11, 30)],
      QuietCountdown(untilPause: _at(1)),
    );
    expect(
      afterComingBack.watch.answerAt(_at(12, 30)),
      const QuietPause(reason: QuietPauseReason.nothingHeard),
    );
  });

  test('a level outside 0 to 1 is refused', () {
    final QuietWatch take = _listeningTake();

    for (final double level in <double>[-0.1, 1.5, double.nan]) {
      expect(
        () => take.withLevel(level, at: _at(1)),
        throwsArgumentError,
        reason: '$level',
      );
    }
  });
}
