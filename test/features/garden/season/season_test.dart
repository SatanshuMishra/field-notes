import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

const int _orders = 200;
const int _days = 21;
const double _north = 53.55;
const double _south = -33.9;

List<double> _progressAt(SeasonMoment moment, SeasonChannel channel) =>
    <double>[
      for (int i = 0; i < _orders; i++)
        turnProgress(moment, i / _orders, channel: channel),
    ];

double _shareAt(List<double> progress, double value) =>
    progress.where((double p) => p == value).length / progress.length;

double _mean(List<double> progress) =>
    progress.reduce((double a, double b) => a + b) / progress.length;

List<List<double>> _throughTurn(
  Season season,
  Season next,
  SeasonChannel channel,
) => <List<double>>[
  for (int k = 0; k <= _days; k++)
    _progressAt(
      SeasonMoment(season: season, next: next, turn: k / _days),
      channel,
    ),
];

void _expectTurning(SeasonMoment moment, Season season, Season next) {
  expect(moment.season, season, reason: '$moment');
  expect(moment.next, next, reason: '$moment');
}

void main() {
  test('the season follows the date and flips for the southern hemisphere', () {
    final DateTime july = DateTime(2026, 7, 15);
    final DateTime january = DateTime(2026, 1, 15);
    final SeasonMoment summer = SeasonMoment.settled(Season.summer);
    expect(summer.season, Season.summer);
    expect(summer.next, Season.summer);
    expect(summer.turn, 0);

    expect(seasonMomentOf(july, latitude: _north), summer);
    expect(seasonMomentOf(july, latitude: 0.0), summer);
    expect(
      seasonMomentOf(july, latitude: _south),
      SeasonMoment.settled(Season.winter),
    );
    expect(
      seasonMomentOf(january, latitude: _north),
      SeasonMoment.settled(Season.winter),
    );
    expect(seasonMomentOf(january, latitude: _south), summer);

    final SeasonMoment springStart = seasonMomentOf(
      DateTime(2026, 3, 1),
      latitude: _north,
    );
    _expectTurning(springStart, Season.winter, Season.spring);
    expect(springStart.turn, closeTo(0.5, 0.01));

    final SeasonMoment turnBegins = seasonMomentOf(
      DateTime(2026, 2, 18, 12),
      latitude: _north,
    );
    _expectTurning(turnBegins, Season.winter, Season.spring);
    expect(turnBegins.turn, lessThanOrEqualTo(0.01));

    final SeasonMoment turnEnds = seasonMomentOf(
      DateTime(2026, 3, 11, 11),
      latitude: _north,
    );
    _expectTurning(turnEnds, Season.winter, Season.spring);
    expect(turnEnds.turn, greaterThanOrEqualTo(0.99));

    expect(
      seasonMomentOf(DateTime(2026, 3, 11, 13), latitude: _north),
      SeasonMoment.settled(Season.spring),
    );

    final SeasonMoment southSpring = seasonMomentOf(
      DateTime(2026, 9, 1),
      latitude: _south,
    );
    _expectTurning(southSpring, Season.winter, Season.spring);
    expect(southSpring.turn, closeTo(0.5, 0.01));

    expect(
      seasonShown(pick: SeasonPick.followsYear, day: july, latitude: _north),
      summer,
    );
    expect(
      seasonShown(pick: SeasonPick.winter, day: july, latitude: _north),
      SeasonMoment.settled(Season.winter),
    );
  });

  test('things turn a few at a time through a turn', () {
    for (final SeasonChannel channel in <SeasonChannel>[
      SeasonChannel.foliage,
      SeasonChannel.ground,
      SeasonChannel.ice,
    ]) {
      final List<List<double>> days = _throughTurn(
        Season.summer,
        Season.autumn,
        channel,
      );
      expect(days.first, everyElement(0.0), reason: '$channel');
      expect(days.last, everyElement(1.0), reason: '$channel');
      for (int k = 1; k <= _days; k++) {
        final String reason = '$channel day $k';
        for (int i = 0; i < _orders; i++) {
          expect(
            days[k][i],
            greaterThanOrEqualTo(days[k - 1][i]),
            reason: '$reason order $i',
          );
        }
        expect(
          _shareAt(days[k], 1) - _shareAt(days[k - 1], 1),
          lessThanOrEqualTo(0.08),
          reason: reason,
        );
        expect(
          _mean(days[k]) - _mean(days[k - 1]),
          lessThanOrEqualTo(0.08),
          reason: reason,
        );
      }
      final List<double> halfway = _progressAt(
        SeasonMoment(season: Season.summer, next: Season.autumn, turn: 0.5),
        channel,
      );
      expect(_shareAt(halfway, 0), greaterThanOrEqualTo(0.2));
      expect(_shareAt(halfway, 1), greaterThanOrEqualTo(0.2));
      expect(
        halfway.where((double p) => p > 0 && p < 1).length / _orders,
        greaterThanOrEqualTo(0.1),
      );
      for (final List<double> day in <List<double>>[...days, halfway]) {
        for (int i = 1; i < _orders; i++) {
          expect(day[i - 1], greaterThanOrEqualTo(day[i]), reason: '$channel');
        }
      }
    }
  });

  test('snow falls within a week and melts over three', () {
    final List<List<double>> snowfall = _throughTurn(
      Season.autumn,
      Season.winter,
      SeasonChannel.snow,
    );
    for (int k = 0; k <= _days; k++) {
      if (k <= 7) {
        expect(snowfall[k], everyElement(0.0), reason: 'day $k');
      }
      if (k >= 14) {
        expect(snowfall[k], everyElement(1.0), reason: 'day $k');
      }
      if (k > 0) {
        expect(
          _shareAt(snowfall[k], 1) - _shareAt(snowfall[k - 1], 1),
          lessThanOrEqualTo(0.2),
          reason: 'day $k',
        );
      }
    }
    final List<double> halfway = _progressAt(
      SeasonMoment(season: Season.autumn, next: Season.winter, turn: 0.5),
      SeasonChannel.snow,
    );
    expect(_shareAt(halfway, 0), greaterThanOrEqualTo(0.15));
    expect(_shareAt(halfway, 1), greaterThanOrEqualTo(0.15));

    final List<List<double>> melt = _throughTurn(
      Season.winter,
      Season.spring,
      SeasonChannel.snow,
    );
    expect(melt.first, everyElement(0.0));
    expect(melt.last, everyElement(1.0));
    for (int k = 1; k <= _days; k++) {
      expect(
        _shareAt(melt[k], 1) - _shareAt(melt[k - 1], 1),
        lessThanOrEqualTo(0.08),
        reason: 'day $k',
      );
    }
  });

  test('glass over the meadow deepens wherever the land has turned lighter '
      'and never trails the snow', () {
    double settled(Season season) =>
        seasonGlassShade(SeasonMoment.settled(season));

    expect(settled(Season.summer), 0);
    expect(settled(Season.autumn), 0);
    expect(settled(Season.spring), greaterThan(0));
    expect(settled(Season.winter), greaterThan(settled(Season.spring)));

    final double winter = settled(Season.winter);
    final double spring = settled(Season.spring);
    for (final (Season, Season) turn in <(Season, Season)>[
      (Season.autumn, Season.winter),
      (Season.winter, Season.spring),
    ]) {
      final List<List<double>> snow = _throughTurn(
        turn.$1,
        turn.$2,
        SeasonChannel.snow,
      );
      double? before;
      for (int k = 0; k <= _days; k++) {
        final double shade = seasonGlassShade(
          SeasonMoment(season: turn.$1, next: turn.$2, turn: k / _days),
        );
        final double snowy = turn.$2 == Season.winter
            ? 1 - _shareAt(snow[k], 0)
            : 1 - _shareAt(snow[k], 1);
        final double low = turn.$2 == Season.winter ? 0 : spring;
        expect(
          shade,
          greaterThanOrEqualTo(low + (winter - low) * (snowy - 1 / _orders)),
          reason: '${turn.$1} to ${turn.$2}, day $k: $snowy of the land snowy',
        );
        if (before != null) {
          expect(
            turn.$2 == Season.winter ? shade >= before : shade <= before,
            isTrue,
            reason: '${turn.$1} to ${turn.$2}, day $k',
          );
        }
        before = shade;
      }
    }
    expect(
      seasonGlassShade(
        const SeasonMoment(season: Season.winter, next: Season.spring, turn: 1),
      ),
      closeTo(spring, 1e-9),
    );
  });

  test('creatures and falling things follow the season', () {
    SeasonLife settled(Season season, {bool night = false}) =>
        seasonLife(SeasonMoment.settled(season), night: night);

    final SeasonLife spring = settled(Season.spring);
    expect(spring.bees, 1);
    expect(spring.butterflies, 1);
    expect(spring.petals, greaterThan(0));
    expect(spring.leaves, 0);
    expect(spring.snowflakes, 0);

    final SeasonLife summer = settled(Season.summer);
    expect(summer.bees, 1);
    expect(summer.butterflies, 1);
    expect(summer.petals, 0);
    expect(summer.leaves, 0);
    expect(summer.snowflakes, 0);

    final SeasonLife autumn = settled(Season.autumn);
    expect(autumn.bees, 0.5);
    expect(autumn.butterflies, 0.5);
    expect(autumn.leaves, greaterThan(0));
    expect(autumn.petals, 0);
    expect(autumn.snowflakes, 0);

    final SeasonLife winter = settled(Season.winter);
    expect(winter.bees, 0);
    expect(winter.butterflies, 0);
    expect(winter.snowflakes, 1);
    expect(winter.petals, 0);
    expect(winter.leaves, 0);

    for (final Season season in Season.values) {
      expect(settled(season).fireflies, 0, reason: '$season by day');
      expect(
        settled(season, night: true).fireflies,
        season == Season.summer ? 1 : 0,
        reason: '$season at night',
      );
    }

    expect(
      seasonLife(
        SeasonMoment(season: Season.autumn, next: Season.winter, turn: 0.25),
        night: false,
      ).snowflakes,
      greaterThan(0),
    );

    final List<double> bees = <double>[
      for (int k = 0; k <= _days; k++)
        seasonLife(
          SeasonMoment(
            season: Season.summer,
            next: Season.autumn,
            turn: k / _days,
          ),
          night: false,
        ).bees,
    ];
    expect(bees.first, 1);
    expect(bees.last, 0.5);
    for (int k = 1; k <= _days; k++) {
      expect(bees[k], lessThanOrEqualTo(bees[k - 1]), reason: 'day $k');
      expect(bees[k - 1] - bees[k], lessThanOrEqualTo(0.1), reason: 'day $k');
    }
  });
}
