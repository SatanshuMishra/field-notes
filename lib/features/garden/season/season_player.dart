import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

const int _hurriedPace = 4;

class SeasonPlayer {
  SeasonPlayer({
    required TickerProvider vsync,
    required this._onMoment,
    SeasonMoment start = const SeasonMoment.settled(Season.summer),
    Duration duration = const Duration(seconds: 8),
  }) : _duration = duration,
       _moment = start,
       _turning = AnimationController(vsync: vsync, duration: duration) {
    _turning
      ..addListener(_tick)
      ..addStatusListener(_settle);
  }

  final ValueChanged<SeasonMoment> _onMoment;
  final Duration _duration;
  final AnimationController _turning;
  SeasonMoment _moment;
  Season _from = Season.summer;
  Season _to = Season.summer;
  SeasonMoment? _waiting;
  bool _hurried = false;
  bool _playing = false;

  SeasonMoment get moment => _moment;

  bool get isTurning => _playing;

  void show(SeasonMoment target, {required bool reduceMotion}) {
    if (reduceMotion) {
      _turning.stop();
      _playing = false;
      _waiting = null;
      _hurried = false;
      _report(target);
      return;
    }
    if (_playing) {
      _waiting = target;
      _hurry();
      return;
    }
    _begin(target);
  }

  void dispose() {
    _turning.dispose();
  }

  void _begin(SeasonMoment target) {
    _hurried = false;
    if (!target.isSettled || target == _moment) {
      _report(target);
      return;
    }
    if (!_moment.isSettled) {
      _finishShowingTurn(target);
      return;
    }
    _play(from: _moment.season, to: target.season, at: 0, pace: 1);
  }

  void _finishShowingTurn(SeasonMoment target) {
    final SeasonMoment showing = _moment;
    if (target.season != showing.next) {
      _waiting = target;
    }
    _play(
      from: showing.season,
      to: showing.next,
      at: showing.turn,
      pace: target.season == showing.next ? 1 : _hurriedPace,
    );
  }

  void _play({
    required Season from,
    required Season to,
    required double at,
    required int pace,
  }) {
    _from = from;
    _to = to;
    _hurried = pace != 1;
    _turning.value = at;
    _playing = true;
    _report(SeasonMoment(season: from, next: to, turn: at));
    _turning.animateTo(1, duration: _remaining(at, pace));
  }

  void _hurry() {
    if (_hurried) {
      return;
    }
    _hurried = true;
    _turning.animateTo(1, duration: _remaining(_turning.value, _hurriedPace));
  }

  Duration _remaining(double at, int pace) => _duration * ((1 - at) / pace);

  void _tick() {
    if (!_playing) {
      return;
    }
    if (_turning.value >= 1) {
      _turning.stop();
      _finish();
      return;
    }
    _report(SeasonMoment(season: _from, next: _to, turn: _turning.value));
  }

  void _settle(AnimationStatus status) {
    if (status == AnimationStatus.completed && _playing) {
      _finish();
    }
  }

  void _finish() {
    _playing = false;
    _report(SeasonMoment.settled(_to));
    final SeasonMoment? waiting = _waiting;
    _waiting = null;
    if (waiting != null) {
      _begin(waiting);
    } else {
      _hurried = false;
    }
  }

  void _report(SeasonMoment moment) {
    _moment = moment;
    _onMoment(moment);
  }
}
