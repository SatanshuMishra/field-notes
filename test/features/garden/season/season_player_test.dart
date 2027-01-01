import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/season/season_player.dart';
import 'package:flutter_test/flutter_test.dart';

const SeasonMoment _summer = SeasonMoment.settled(Season.summer);

SeasonPlayer _player(WidgetTester tester, List<SeasonMoment> seen) {
  final SeasonPlayer player = SeasonPlayer(
    vsync: tester,
    onMoment: seen.add,
    start: _summer,
  );
  addTearDown(player.dispose);
  return player;
}

void main() {
  testWidgets('a newly picked season plays its turn over eight seconds', (
    WidgetTester tester,
  ) async {
    final List<SeasonMoment> turning = <SeasonMoment>[];
    final SeasonPlayer player = _player(tester, turning);
    player.show(const SeasonMoment.settled(Season.autumn), reduceMotion: false);

    await tester.pump(Duration.zero);
    expect(turning.last.season, Season.summer);
    expect(turning.last.next, Season.autumn);
    expect(turning.last.turn, 0);

    await tester.pump(const Duration(seconds: 4));
    expect(turning.last.season, Season.summer);
    expect(turning.last.next, Season.autumn);
    expect(turning.last.turn, closeTo(0.5, 0.02));

    await tester.pump(const Duration(seconds: 4));
    expect(turning.last, const SeasonMoment.settled(Season.autumn));
    final List<SeasonMoment> turns = turning
        .where((SeasonMoment moment) => !moment.isSettled)
        .toList();
    for (int i = 1; i < turns.length; i++) {
      expect(turns[i].season, Season.summer);
      expect(turns[i].next, Season.autumn);
      expect(turns[i].turn, greaterThanOrEqualTo(turns[i - 1].turn));
    }
    expect(tester.binding.transientCallbackCount, 0);

    final List<SeasonMoment> atOnce = <SeasonMoment>[];
    _player(
      tester,
      atOnce,
    ).show(const SeasonMoment.settled(Season.winter), reduceMotion: true);
    expect(atOnce, <SeasonMoment>[const SeasonMoment.settled(Season.winter)]);
    expect(tester.binding.transientCallbackCount, 0);

    const SeasonMoment ofTheYear = SeasonMoment(
      season: Season.summer,
      next: Season.autumn,
      turn: 0.3,
    );
    final List<SeasonMoment> given = <SeasonMoment>[];
    _player(tester, given).show(ofTheYear, reduceMotion: false);
    expect(given, <SeasonMoment>[ofTheYear]);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets(
    'a season picked during a turn waits for it to finish at four times its '
    'pace',
    (WidgetTester tester) async {
      final List<SeasonMoment> seen = <SeasonMoment>[];
      final SeasonPlayer player = _player(tester, seen);
      player.show(
        const SeasonMoment.settled(Season.autumn),
        reduceMotion: false,
      );
      await tester.pump(Duration.zero);
      await tester.pump(const Duration(seconds: 4));
      player.show(
        const SeasonMoment.settled(Season.winter),
        reduceMotion: false,
      );
      await tester.pump(Duration.zero);
      await tester.pump(const Duration(milliseconds: 1001));
      expect(seen, contains(const SeasonMoment.settled(Season.autumn)));
      expect(player.moment.season, Season.autumn);
      expect(player.moment.next, Season.winter);

      await tester.pump(const Duration(seconds: 8));
      expect(player.moment, const SeasonMoment.settled(Season.winter));
      for (int i = 1; i < seen.length; i++) {
        final SeasonMoment before = seen[i - 1];
        final SeasonMoment after = seen[i];
        final bool sameTurn =
            before.season == after.season && before.next == after.next;
        final bool turnEnds = after.isSettled && after.season == before.next;
        final bool nextBegins =
            before.isSettled && after.season == before.season;
        expect(
          sameTurn || turnEnds || nextBegins,
          isTrue,
          reason: '$before then $after',
        );
      }
      expect(tester.binding.transientCallbackCount, 0);
    },
  );
}
