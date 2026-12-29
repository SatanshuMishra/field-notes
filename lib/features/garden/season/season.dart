import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';

enum Season { spring, summer, autumn, winter }

enum SeasonChannel { foliage, ground, snow, ice }

const double seasonTurnDays = 21;
const double _halfTurnDays = seasonTurnDays / 2;
const double _microsPerDay = 24 * 60 * 60 * 1000 * 1000;
const double _lastStart = 0.75;
const double _changeSpan = 0.25;
const double _snowfallStart = 1 / 3;
const double _snowfallPace = 3;
const double _snowflakesFrom = 0.1;
const double _snowflakesTo = 0.5;
const double _winterGlassShade = 0.55;
const double _springGlassShade = 0.2;
const List<int> _startMonths = <int>[3, 6, 9, 12];

class SeasonMoment {
  const SeasonMoment({
    required this.season,
    required this.next,
    required this.turn,
  }) : assert(turn >= 0 && turn <= 1, 'turn must be between 0 and 1');

  const SeasonMoment.settled(Season season)
    : this(season: season, next: season, turn: 0);

  final Season season;
  final Season next;
  final double turn;

  bool get isSettled => season == next;

  @override
  bool operator ==(Object other) =>
      other is SeasonMoment &&
      other.season == season &&
      other.next == next &&
      other.turn == turn;

  @override
  int get hashCode => Object.hash(season, next, turn);

  @override
  String toString() => 'SeasonMoment($season -> $next, turn $turn)';
}

class SeasonLife {
  const SeasonLife({
    required this.bees,
    required this.butterflies,
    required this.fireflies,
    required this.snowflakes,
    required this.petals,
    required this.leaves,
  });

  final double bees;
  final double butterflies;
  final double fireflies;
  final double snowflakes;
  final double petals;
  final double leaves;

  @override
  bool operator ==(Object other) =>
      other is SeasonLife &&
      other.bees == bees &&
      other.butterflies == butterflies &&
      other.fireflies == fireflies &&
      other.snowflakes == snowflakes &&
      other.petals == petals &&
      other.leaves == leaves;

  @override
  int get hashCode =>
      Object.hash(bees, butterflies, fireflies, snowflakes, petals, leaves);

  @override
  String toString() =>
      'SeasonLife(bees $bees, butterflies $butterflies, fireflies $fireflies, '
      'snowflakes $snowflakes, petals $petals, leaves $leaves)';
}

Season _enteredAt(int month, {required bool north}) => switch ((month, north)) {
  (3, true) || (9, false) => Season.spring,
  (6, true) || (12, false) => Season.summer,
  (9, true) || (3, false) => Season.autumn,
  (12, true) || (6, false) => Season.winter,
  _ => throw ArgumentError.value(month, 'month', 'is not a season start'),
};

Season _before(Season season) => switch (season) {
  Season.spring => Season.winter,
  Season.summer => Season.spring,
  Season.autumn => Season.summer,
  Season.winter => Season.autumn,
};

double _daysOf(DateTime moment) =>
    moment.microsecondsSinceEpoch / _microsPerDay;

SeasonMoment seasonMomentOf(DateTime day, {required double latitude}) {
  if (latitude.isNaN || latitude < -90 || latitude > 90) {
    throw ArgumentError.value(latitude, 'latitude', 'must be -90 to 90');
  }
  final bool north = latitude >= 0;
  final double at = _daysOf(
    DateTime.utc(
      day.year,
      day.month,
      day.day,
      day.hour,
      day.minute,
      day.second,
      day.millisecond,
      day.microsecond,
    ),
  );
  double? latestStart;
  Season latest = Season.winter;
  for (int year = day.year - 1; year <= day.year + 1; year++) {
    for (final int month in _startMonths) {
      final double start = _daysOf(DateTime.utc(year, month));
      final Season entered = _enteredAt(month, north: north);
      final double into = at - (start - _halfTurnDays);
      if (into >= 0 && into < seasonTurnDays) {
        return SeasonMoment(
          season: _before(entered),
          next: entered,
          turn: into / seasonTurnDays,
        );
      }
      if (start <= at && (latestStart == null || start > latestStart)) {
        latestStart = start;
        latest = entered;
      }
    }
  }
  return SeasonMoment.settled(latest);
}

SeasonMoment seasonShown({
  required SeasonPick pick,
  required DateTime day,
  required double latitude,
}) => switch (pick) {
  SeasonPick.followsYear => seasonMomentOf(day, latitude: latitude),
  SeasonPick.spring => SeasonMoment.settled(Season.spring),
  SeasonPick.summer => SeasonMoment.settled(Season.summer),
  SeasonPick.autumn => SeasonMoment.settled(Season.autumn),
  SeasonPick.winter => SeasonMoment.settled(Season.winter),
};

double seasonOrder(int seed, int id) =>
    MeadowRandom(meadowItemSeed(seed, id)).next();

double _clamped(double value) => value.clamp(0.0, 1.0).toDouble();

double _smoothstep(double x) => x * x * (3 - 2 * x);

double _channelTurn(SeasonMoment moment, SeasonChannel channel) =>
    switch (channel) {
      SeasonChannel.snow when moment.next == Season.winter => _clamped(
        (moment.turn - _snowfallStart) * _snowfallPace,
      ),
      SeasonChannel.snow ||
      SeasonChannel.foliage ||
      SeasonChannel.ground ||
      SeasonChannel.ice => moment.turn,
    };

double turnProgress(
  SeasonMoment moment,
  double order, {
  SeasonChannel channel = SeasonChannel.foliage,
}) {
  if (order.isNaN || order < 0 || order > 1) {
    throw ArgumentError.value(order, 'order', 'must be between 0 and 1');
  }
  if (moment.isSettled) {
    return 0;
  }
  final double t = _channelTurn(moment, channel);
  return _smoothstep(_clamped((t - order * _lastStart) / _changeSpan));
}

SeasonLife _settledLife(Season season, {required bool night}) =>
    switch (season) {
      Season.spring => const SeasonLife(
        bees: 1,
        butterflies: 1,
        fireflies: 0,
        snowflakes: 0,
        petals: 1,
        leaves: 0,
      ),
      Season.summer => SeasonLife(
        bees: 1,
        butterflies: 1,
        fireflies: night ? 1 : 0,
        snowflakes: 0,
        petals: 0,
        leaves: 0,
      ),
      Season.autumn => const SeasonLife(
        bees: 0.5,
        butterflies: 0.5,
        fireflies: 0,
        snowflakes: 0,
        petals: 0,
        leaves: 1,
      ),
      Season.winter => const SeasonLife(
        bees: 0,
        butterflies: 0,
        fireflies: 0,
        snowflakes: 1,
        petals: 0,
        leaves: 0,
      ),
    };

double _between(double from, double to, double t) => from + (to - from) * t;

SeasonLife seasonLife(SeasonMoment moment, {required bool night}) {
  final SeasonLife from = _settledLife(moment.season, night: night);
  if (moment.isSettled) {
    return from;
  }
  final SeasonLife to = _settledLife(moment.next, night: night);
  final double t = moment.turn;
  final double snowfall = moment.next == Season.winter
      ? _clamped((t - _snowflakesFrom) / (_snowflakesTo - _snowflakesFrom))
      : t;
  return SeasonLife(
    bees: _between(from.bees, to.bees, t),
    butterflies: _between(from.butterflies, to.butterflies, t),
    fireflies: _between(from.fireflies, to.fireflies, t),
    snowflakes: _between(from.snowflakes, to.snowflakes, snowfall),
    petals: _between(from.petals, to.petals, t),
    leaves: _between(from.leaves, to.leaves, t),
  );
}

double _glassShadeOf(Season season) => switch (season) {
  Season.winter => _winterGlassShade,
  Season.spring => _springGlassShade,
  Season.summer || Season.autumn => 0,
};

double seasonGlassShade(SeasonMoment moment) {
  final double from = _glassShadeOf(moment.season);
  if (moment.isSettled) {
    return from;
  }
  final double to = _glassShadeOf(moment.next);
  final bool snow =
      moment.season == Season.winter || moment.next == Season.winter;
  final double t = _channelTurn(
    moment,
    snow ? SeasonChannel.snow : SeasonChannel.foliage,
  );
  final double begun = _clamped(t / _lastStart);
  final double finished = _clamped((t - _changeSpan) / _lastStart);
  return from + (to - from) * (to > from ? begun : finished);
}
