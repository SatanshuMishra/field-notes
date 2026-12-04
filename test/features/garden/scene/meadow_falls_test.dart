import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

const int _approvedYear = 2026;

MeadowYear _year() => MeadowYear.build(
  days: const <Day>[],
  entryCounts: const <String, int>{},
  year: _approvedYear,
  today: DateTime(_approvedYear + 1, 3, 1),
);

MeadowTerrain _meadow(int key, MeadowYear year) => buildMeadowTerrain(
  seed: meadowSeed((key + 1) * 7919, _approvedYear),
  year: year,
);

const List<List<(double, double, double)>> _approved =
    <List<(double, double, double)>>[
      <(double, double, double)>[(476.95, 477.732, 333.1)],
      <(double, double, double)>[
        (506.435, 506.433, 326.8),
        (331.552, 329.218, 334.1),
      ],
      <(double, double, double)>[(564.527, 561.299, 324.9)],
      <(double, double, double)>[(374.422, 375.678, 332)],
      <(double, double, double)>[(894.804, 898.033, 329.1)],
      <(double, double, double)>[(1008.365, 1010.5, 332.218)],
      <(double, double, double)>[(914.925, 915.818, 330.7)],
      <(double, double, double)>[
        (1144.322, 1147.895, 336.2),
        (959.352, 958.533, 330.474),
      ],
      <(double, double, double)>[(965.953, 959.411, 329.3)],
      <(double, double, double)>[(888.293, 887.585, 326.2)],
      <(double, double, double)>[(1060, 1061.466, 333.9)],
      <(double, double, double)>[(652, 652.908, 329.02)],
    ];

void main() {
  test('twelve meadows get the approved waterfalls', () {
    final MeadowYear year = _year();
    for (int key = 0; key < _approved.length; key++) {
      final List<MeadowFall> falls = _meadow(key, year).mountains.falls;
      expect(falls, hasLength(_approved[key].length), reason: 'key $key');
      for (int i = 0; i < falls.length; i++) {
        final (double lipX, double footX, double base) = _approved[key][i];
        expect(falls[i].lipX, closeTo(lipX, 0.01), reason: 'key $key fall $i');
        expect(
          falls[i].footX,
          closeTo(footX, 0.01),
          reason: 'key $key fall $i',
        );
        expect(falls[i].base, closeTo(base, 0.5), reason: 'key $key fall $i');
      }
    }
  });

  test('every waterfall reaches the lake surface', () {
    final MeadowYear year = _year();
    for (int key = 0; key < 200; key++) {
      final MeadowTerrain terrain = _meadow(key, year);
      final List<MeadowFall> falls = terrain.mountains.falls;
      for (final MeadowFall fall in falls) {
        expect(
          fall.base,
          terrain.water.lakeTopAt(fall.lipX) + 1,
          reason: 'key $key',
        );
      }
      if (terrain.climate.moisture <= 0.55) {
        expect(falls, hasLength(1), reason: 'key $key');
      }
      if (falls.length == 2) {
        expect(
          (falls[0].footX - falls[1].footX).abs(),
          greaterThan(130),
          reason: 'key $key',
        );
      }
    }
  });

  test('each waterfall carries eight droplets, three puffs and two rings', () {
    final MeadowYear year = _year();
    for (int key = 0; key < 12; key++) {
      for (final MeadowFall fall in _meadow(key, year).mountains.falls) {
        expect(fall.spray, hasLength(8));
        for (final MeadowDroplet drop in fall.spray) {
          expect(drop.rise, inInclusiveRange(10, 26));
          expect(drop.duration, inInclusiveRange(1.9, 3.3));
          expect(drop.delay, inInclusiveRange(-3.3, 0));
          expect(drop.dx, inInclusiveRange(-5, 5));
        }
        expect(fall.puffs, hasLength(3));
        for (final MeadowPuff puff in fall.puffs) {
          expect(puff.rise, inInclusiveRange(14, 24));
          expect(puff.duration, inInclusiveRange(5, 6.8));
        }
        expect(
          <(double, double)>[
            for (final MeadowFallRing ring in fall.rings)
              (ring.delay, ring.period),
          ],
          <(double, double)>[(0, 3.4), (-1.7, 3.4)],
        );
        expect(fall.streaks, isNotEmpty);
        for (final MeadowStreak streak in fall.streaks) {
          expect(
            <double>[...streak.shape.dash, streak.travel, streak.period],
            anyOf(<Matcher>[
              equals(<double>[5, 9, 28, 1.1]),
              equals(<double>[3, 13, 32, 0.91]),
            ]),
          );
          expect(streak.phase, inInclusiveRange(0, 1));
        }
      }
    }
  });
}
