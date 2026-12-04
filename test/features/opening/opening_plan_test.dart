import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/garden_plant_geometry.dart';
import 'package:field_notes/features/opening/opening_plan.dart';

const double _exact = 1e-9;

final List<BloomDisc> _discs = peonyPlantParts.whereType<BloomDisc>().toList(
  growable: false,
);

const Map<OpeningInk, int> _discOf = <OpeningInk, int>{
  OpeningInk.disc0: 0,
  OpeningInk.disc1: 1,
  OpeningInk.disc2: 2,
  OpeningInk.disc3: 3,
  OpeningInk.disc4: 4,
  OpeningInk.disc5: 5,
};

double _distanceTo(Offset point, BloomDisc disc) =>
    (point - Offset(disc.cx, disc.cy)).distance;

double _lastEnd(OpeningPlan plan, Set<OpeningInk> inks) => plan.strokes
    .where((OpeningStroke stroke) => inks.contains(stroke.ink))
    .map((OpeningStroke stroke) => stroke.end)
    .reduce(math.max);

double _latestWashEnd(OpeningPlan plan) =>
    plan.washes.values.map((OpeningSpan wash) => wash.end).reduce(math.max);

double _lastShed(OpeningPlan plan) => plan.sheds.values.reduce(math.max);

void main() {
  test('the pen inks the core, the crease, the petals front to back, the stem, '
      'the mound and tufts, then each leaf and its vein', () {
    final OpeningPlan plan = openingPlan();

    expect(
      plan.strokes.map((OpeningStroke stroke) => stroke.ink).toList(),
      <OpeningInk>[
        OpeningInk.disc5,
        OpeningInk.crease,
        OpeningInk.disc3,
        OpeningInk.disc4,
        OpeningInk.disc1,
        OpeningInk.disc2,
        OpeningInk.disc0,
        OpeningInk.stem,
        OpeningInk.mound,
        OpeningInk.tuft,
        OpeningInk.tuft,
        OpeningInk.tuft,
        OpeningInk.tuft,
        OpeningInk.leftLeaf,
        OpeningInk.leftVein,
        OpeningInk.rightLeaf,
        OpeningInk.rightVein,
      ],
    );
    expect(plan.strokes.first.start, closeTo(0.05, _exact));
  });

  test('one pen draws one stroke at a time', () {
    final List<OpeningStroke> strokes = openingPlan().strokes;

    for (int i = 1; i < strokes.length; i++) {
      final OpeningStroke previous = strokes[i - 1];
      final double lift = previous.ink == OpeningInk.tuft ? 0.012 : 0.022;
      expect(
        strokes[i].start,
        closeTo(previous.end + lift, _exact),
        reason: 'stroke $i (${strokes[i].ink})',
      );
    }
  });

  test('no petal line is drawn where a petal in front covers it', () {
    final List<OpeningStroke> discStrokes = openingPlan().strokes
        .where((OpeningStroke stroke) => _discOf.containsKey(stroke.ink))
        .toList();
    expect(discStrokes, hasLength(6));

    for (final OpeningStroke stroke in discStrokes) {
      final int index = _discOf[stroke.ink]!;
      for (int later = index + 1; later < _discs.length; later++) {
        for (final Offset point in stroke.points) {
          expect(
            _distanceTo(point, _discs[later]),
            greaterThanOrEqualTo(_discs[later].r - 0.1),
            reason: '${stroke.ink} at $point lies inside disc$later',
          );
        }
      }
    }
  });

  test('every visible petal outline is drawn', () {
    final List<OpeningStroke> strokes = openingPlan().strokes;

    for (int index = 0; index < _discs.length; index++) {
      final BloomDisc disc = _discs[index];
      final List<Offset> drawn = <Offset>[
        for (final OpeningStroke stroke in strokes)
          if (_discOf[stroke.ink] == index) ...stroke.points,
      ];
      final List<Offset> showing =
          <Offset>[
            for (int k = 0; k < 720; k++)
              Offset(
                disc.cx + disc.r * math.cos(2 * math.pi * k / 720),
                disc.cy + disc.r * math.sin(2 * math.pi * k / 720),
              ),
          ].where((Offset point) {
            for (int later = index + 1; later < _discs.length; later++) {
              if (_distanceTo(point, _discs[later]) < _discs[later].r + 0.5) {
                return false;
              }
            }
            return true;
          }).toList();
      expect(showing, isNotEmpty, reason: 'disc$index shows nothing');

      final int covered = showing
          .where(
            (Offset point) =>
                drawn.any((Offset ink) => (ink - point).distance <= 0.6),
          )
          .length;
      expect(
        covered / showing.length,
        greaterThanOrEqualTo(0.97),
        reason: 'disc$index draws $covered of ${showing.length} showing points',
      );
    }
  });

  test('the stem line stops at the flower and at the soil', () {
    final OpeningStroke stem = openingPlan().strokes.singleWhere(
      (OpeningStroke stroke) => stroke.ink == OpeningInk.stem,
    );

    for (final Offset point in stem.points) {
      expect(point.dy, lessThan(184.2), reason: '$point reaches the soil');
      for (final BloomDisc disc in _discs) {
        expect(
          _distanceTo(point, disc),
          greaterThanOrEqualTo(disc.r + 1),
          reason: '$point reaches the flower',
        );
      }
    }
    expect(stem.points.first.dy, lessThan(stem.points.last.dy));
  });

  test('every stroke moves at one pen speed', () {
    for (final OpeningStroke stroke in openingPlan().strokes) {
      double summed = 0;
      for (int i = 1; i < stroke.points.length; i++) {
        summed += (stroke.points[i] - stroke.points[i - 1]).distance;
      }
      expect(stroke.length, closeTo(summed, 1e-6), reason: '${stroke.ink}');
      expect(
        stroke.end - stroke.start,
        closeTo(math.max(0.035, stroke.length / 1250), _exact),
        reason: '${stroke.ink}',
      );
    }
  });

  test('the colour of each part washes in after the pen leaves it', () {
    final OpeningPlan plan = openingPlan();
    final Map<OpeningInk, Set<OpeningInk>> owned =
        <OpeningInk, Set<OpeningInk>>{
          OpeningInk.disc0: <OpeningInk>{OpeningInk.disc0},
          OpeningInk.disc1: <OpeningInk>{OpeningInk.disc1},
          OpeningInk.disc2: <OpeningInk>{OpeningInk.disc2},
          OpeningInk.disc3: <OpeningInk>{OpeningInk.disc3},
          OpeningInk.disc4: <OpeningInk>{OpeningInk.disc4},
          OpeningInk.disc5: <OpeningInk>{OpeningInk.disc5, OpeningInk.crease},
          OpeningInk.leftLeaf: <OpeningInk>{
            OpeningInk.leftLeaf,
            OpeningInk.leftVein,
          },
          OpeningInk.rightLeaf: <OpeningInk>{
            OpeningInk.rightLeaf,
            OpeningInk.rightVein,
          },
          OpeningInk.mound: <OpeningInk>{OpeningInk.mound, OpeningInk.tuft},
        };

    expect(plan.washes.keys.toSet(), owned.keys.toSet());
    for (final MapEntry<OpeningInk, Set<OpeningInk>> part in owned.entries) {
      final OpeningSpan wash = plan.washes[part.key]!;
      expect(
        wash.start,
        closeTo(_lastEnd(plan, part.value) + 0.04, _exact),
        reason: '${part.key}',
      );
      expect(
        wash.end - wash.start,
        closeTo(0.36, _exact),
        reason: '${part.key}',
      );
    }
  });

  test('the wind starts as the last colour settles and blows in three gusts '
      'that never stop', () {
    final OpeningPlan plan = openingPlan();

    expect(plan.windStart, closeTo(_latestWashEnd(plan) - 0.3, _exact));
    expect(plan.gusts, hasLength(3));
    expect(plan.gusts.map((OpeningGust gust) => gust.speed).toList(), <double>[
      660,
      560,
      520,
    ]);
    expect(plan.gusts.map((OpeningGust gust) => gust.comet).toList(), <double>[
      210,
      180,
      160,
    ]);
    expect(plan.gusts[0].start, closeTo(plan.windStart, _exact));
    expect(plan.windArrival - plan.windStart, closeTo(0.2286, 0.002));
    expect(plan.lift - plan.windStart, closeTo(0.7041, 0.002));
    expect(plan.gusts[1].start - plan.windStart, closeTo(0.3113, 0.002));
    expect(plan.gusts[2].start - plan.windStart, closeTo(0.4055, 0.002));
  });

  test('the bloom turns clockwise with the wind', () {
    final OpeningPlan plan = openingPlan();
    final double start = plan.spin.start;
    final double lift = plan.lift;
    final double w0 = 160 / (lift - start);

    expect(
      start,
      closeTo(math.max(plan.windArrival, _latestWashEnd(plan)), _exact),
    );
    expect(plan.spin.end, closeTo(lift, _exact));
    expect(openingHeadSpinAt(plan, start), closeTo(0, _exact));
    expect(openingHeadSpinAt(plan, start - 0.1), closeTo(0, _exact));
    expect(openingHeadSpinAt(plan, (start + lift) / 2), closeTo(20, _exact));
    expect(openingHeadSpinAt(plan, lift), closeTo(80, _exact));
    expect(
      openingHeadSpinAt(plan, lift + 0.25),
      closeTo(80 + w0 * 0.25 * (1 - math.exp(-1)), _exact),
    );
    double previous = openingHeadSpinAt(plan, start);
    for (double t = start; t <= plan.total; t += 0.01) {
      final double turn = openingHeadSpinAt(plan, t);
      expect(turn, greaterThanOrEqualTo(previous), reason: 'at $t s');
      expect(turn, lessThan(80 + w0 * 0.25), reason: 'at $t s');
      previous = turn;
    }
  });

  test('the stem bends with the gusts and springs back after the last piece '
      'leaves', () {
    final OpeningPlan plan = openingPlan();
    final OpeningSpan bend = plan.bend;
    final double release = plan.bendRelease;

    expect(
      bend.start,
      closeTo(math.max(plan.windArrival - 0.08, _latestWashEnd(plan)), _exact),
    );
    expect(bend.end, closeTo(bend.start + 0.33, _exact));
    expect(release, closeTo(_lastShed(plan) + 0.06, _exact));
    expect(openingBendAt(plan, bend.start - 0.01), closeTo(0, _exact));
    expect(
      openingBendAt(plan, (bend.start + bend.end) / 2),
      closeTo(0.85 * (1 - math.pow(0.5, 3)), _exact),
    );
    expect(openingBendAt(plan, bend.end), closeTo(0.85, _exact));
    expect(openingBendAt(plan, bend.end + 0.05), closeTo(0.85, _exact));
    expect(openingBendAt(plan, release), closeTo(0.85, _exact));
    expect(
      openingBendAt(plan, release + 0.1),
      closeTo(0.85 * math.exp(-3.2 * 0.1) * math.cos(0.8), _exact),
    );
  });

  test(
    'the bloom sheds into the wrapping gust and the next gusts take the rest',
    () {
      final OpeningPlan plan = openingPlan();
      final Map<OpeningInk, double> sheds = plan.sheds;
      final double lift = plan.lift;

      expect(sheds.keys.toSet(), <OpeningInk>{
        OpeningInk.disc0,
        OpeningInk.disc1,
        OpeningInk.disc2,
        OpeningInk.disc3,
        OpeningInk.disc4,
        OpeningInk.disc5,
        OpeningInk.leftLeaf,
        OpeningInk.rightLeaf,
      });
      final Map<OpeningInk, double> wrapped = <OpeningInk, double>{
        OpeningInk.disc0: 0.3455,
        OpeningInk.disc2: 0.4372,
        OpeningInk.disc3: 0.6521,
      };
      for (final MapEntry<OpeningInk, double> shed in wrapped.entries) {
        final double at = sheds[shed.key]!;
        expect(
          at - plan.windStart,
          closeTo(shed.value, 0.003),
          reason: '${shed.key}',
        );
        expect(
          at,
          greaterThanOrEqualTo(plan.spin.start + 0.04),
          reason: '${shed.key}',
        );
      }
      expect(sheds[OpeningInk.disc0]!, lessThan(sheds[OpeningInk.disc2]!));
      expect(sheds[OpeningInk.disc2]!, lessThan(sheds[OpeningInk.disc3]!));
      expect(sheds[OpeningInk.disc3]!, lessThan(lift));
      final Map<OpeningInk, double> afterLift = <OpeningInk, double>{
        OpeningInk.disc1: 0,
        OpeningInk.disc4: 0.06,
        OpeningInk.leftLeaf: 0.1,
        OpeningInk.disc5: 0.14,
        OpeningInk.rightLeaf: 0.2,
      };
      for (final MapEntry<OpeningInk, double> shed in afterLift.entries) {
        expect(
          sheds[shed.key],
          closeTo(lift + shed.value, _exact),
          reason: '${shed.key}',
        );
      }
    },
  );

  test('Today is ready at about 2.8 seconds', () {
    final OpeningPlan plan = openingPlan();
    final double lastShed = _lastShed(plan);

    expect(plan.reveal.start, closeTo(lastShed + 0.06, _exact));
    expect(plan.reveal.end, closeTo(lastShed + 0.6, _exact));
    expect(plan.reveal.end, inInclusiveRange(2.75, 2.81));
    expect(plan.total, closeTo(plan.reveal.end + 0.6, _exact));
  });

  test(
    'reduce motion draws everything at once and crossfades in 0.3 seconds',
    () {
      final OpeningPlan moving = openingPlan();
      final OpeningPlan still = openingPlan(still: true);

      expect(still.still, isTrue);
      expect(still.strokes, hasLength(moving.strokes.length));
      for (int i = 0; i < still.strokes.length; i++) {
        expect(still.strokes[i].ink, moving.strokes[i].ink);
        expect(still.strokes[i].points, moving.strokes[i].points);
        expect(still.strokes[i].start, 0);
        expect(still.strokes[i].end, 0);
      }
      expect(still.washes.keys.toSet(), moving.washes.keys.toSet());
      for (final OpeningSpan wash in still.washes.values) {
        expect(wash.start, 0);
        expect(wash.end, 0);
      }
      expect(still.gusts, isEmpty);
      expect(still.sheds, isEmpty);
      for (final double t in <double>[0, 1, 2, 3]) {
        expect(openingBendAt(still, t), 0, reason: 'at $t s');
        expect(openingHeadSpinAt(still, t), 0, reason: 'at $t s');
      }
      expect(still.reveal.start, closeTo(0.4, _exact));
      expect(still.reveal.end, closeTo(0.7, _exact));
      expect(still.total, closeTo(0.7, _exact));
    },
  );
}
