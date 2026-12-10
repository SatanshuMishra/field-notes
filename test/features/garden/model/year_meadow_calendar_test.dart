import 'package:field_notes/features/garden/model/year_meadow_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const Map<int, int> noPicks = <int, int>{};
  const Map<int, int> picked2027 = <int, int>{2027: 5};
  const Set<int> noneReplayed = <int>{};

  test(
    'the 2027 button waits coral from December 25 until 11 pm on December 31',
    () {
      final List<YearMeadowMoment> moments =
          <DateTime>[
            DateTime(2026, 12, 24, 23, 59),
            DateTime(2026, 12, 25),
            DateTime(2026, 12, 31, 22, 59),
            DateTime(2026, 12, 31, 23),
          ].map((DateTime local) {
            return yearMeadowAt(local, picks: noPicks, replayed: noneReplayed);
          }).toList();

      expect(moments.map((YearMeadowMoment moment) => moment.nextYear), <int>[
        2027,
        2027,
        2027,
        2027,
      ]);
      expect(
        moments.map((YearMeadowMoment moment) => moment.nextYearButton),
        <NextYearButton>[
          NextYearButton.hidden,
          NextYearButton.open,
          NextYearButton.open,
          NextYearButton.hidden,
        ],
      );
      expect(moments[1].pickerLine, "Pick where 2027's flowers grow.");
      expect(moments[2].pickerLine, "Pick where 2027's flowers grow.");
    },
  );

  test('a kept 2027 meadow turns quiet and locks at 11 pm', () {
    final YearMeadowMoment lastWeek = yearMeadowAt(
      DateTime(2026, 12, 28, 12),
      picks: picked2027,
      replayed: noneReplayed,
    );
    final YearMeadowMoment lastHour = yearMeadowAt(
      DateTime(2026, 12, 31, 23, 30),
      picks: picked2027,
      replayed: noneReplayed,
    );
    final YearMeadowMoment newYear = yearMeadowAt(
      DateTime(2027),
      picks: picked2027,
      replayed: noneReplayed,
    );

    expect(lastWeek.nextYearButton, NextYearButton.kept);
    expect(lastWeek.pickerLine, 'Change it any time until December 31.');
    expect(lastHour.nextYearButton, NextYearButton.locked);
    expect(lastHour.pickerLine, 'It opens at midnight.');
    expect(newYear.nextYear, 2028);
    expect(newYear.nextYearButton, NextYearButton.hidden);
    expect(newYear.pickerLine, isNull);
  });

  test('Your meadows lists 2027 only while the button shows', () {
    final List<bool> listed = <YearMeadowMoment>[
      yearMeadowAt(
        DateTime(2026, 12, 24, 12),
        picks: noPicks,
        replayed: noneReplayed,
      ),
      yearMeadowAt(
        DateTime(2026, 12, 25, 12),
        picks: noPicks,
        replayed: noneReplayed,
      ),
      yearMeadowAt(
        DateTime(2026, 12, 31, 23, 30),
        picks: noPicks,
        replayed: noneReplayed,
      ),
      yearMeadowAt(
        DateTime(2026, 12, 31, 23, 30),
        picks: picked2027,
        replayed: noneReplayed,
      ),
    ].map((YearMeadowMoment moment) => moment.listsNextYear).toList();

    expect(listed, <bool>[false, true, false, true]);
  });

  test('a picked year offers the replay of last year for its first week until used', () {
    final List<int?> replays = <YearMeadowMoment>[
      yearMeadowAt(DateTime(2027), picks: picked2027, replayed: noneReplayed),
      yearMeadowAt(
        DateTime(2027, 1, 7, 23, 59),
        picks: picked2027,
        replayed: noneReplayed,
      ),
      yearMeadowAt(
        DateTime(2027, 1, 8),
        picks: picked2027,
        replayed: noneReplayed,
      ),
      yearMeadowAt(
        DateTime(2027, 1, 3, 12),
        picks: picked2027,
        replayed: <int>{2026},
      ),
      yearMeadowAt(
        DateTime(2027, 1, 3, 12),
        picks: noPicks,
        replayed: noneReplayed,
      ),
    ].map((YearMeadowMoment moment) => moment.replayYear).toList();

    expect(replays, <int?>[2026, 2026, null, null, null]);
  });

  test('from 2027 on a year with no pick needs one', () {
    final YearMeadowMoment unpicked = yearMeadowAt(
      DateTime(2027, 1, 5, 12),
      picks: noPicks,
      replayed: noneReplayed,
    );
    final YearMeadowMoment picked = yearMeadowAt(
      DateTime(2027, 1, 5, 12),
      picks: picked2027,
      replayed: noneReplayed,
    );
    final YearMeadowMoment beforePicking = yearMeadowAt(
      DateTime(2026, 6, 1, 12),
      picks: noPicks,
      replayed: noneReplayed,
    );
    final YearMeadowMoment lastWeekUnpicked = yearMeadowAt(
      DateTime(2027, 12, 26, 12),
      picks: noPicks,
      replayed: noneReplayed,
    );

    expect(
      <bool>[
        unpicked.needsPick,
        picked.needsPick,
        beforePicking.needsPick,
        lastWeekUnpicked.needsPick,
      ],
      <bool>[true, false, false, true],
    );
    expect(lastWeekUnpicked.nextYear, 2028);
    expect(lastWeekUnpicked.nextYearButton, NextYearButton.open);
  });
}
