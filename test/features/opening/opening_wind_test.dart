import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/features/opening/opening_layout.dart';
import 'package:field_notes/features/opening/opening_plan.dart';
import 'package:field_notes/features/opening/opening_wind.dart';

const double _frame = 1 / 240;

typedef _Cover = ({String name, Size size, ShellLayout shell, double inset});

const _Cover _phone = (
  name: '384x832 phone',
  size: Size(384, 832),
  shell: ShellLayout.bottomBar,
  inset: 34,
);
const _Cover _smallPhone = (
  name: '360x780 phone',
  size: Size(360, 780),
  shell: ShellLayout.bottomBar,
  inset: 24,
);
const _Cover _landscapePhone = (
  name: '915x412 landscape phone',
  size: Size(915, 412),
  shell: ShellLayout.bottomBar,
  inset: 24,
);
const _Cover _desktop = (
  name: '1140x726 desktop',
  size: Size(1140, 726),
  shell: ShellLayout.sidebar,
  inset: 0,
);

const List<_Cover> _covers = <_Cover>[
  _phone,
  _smallPhone,
  _landscapePhone,
  (
    name: '1280x800 landscape tablet',
    size: Size(1280, 800),
    shell: ShellLayout.bottomBar,
    inset: 24,
  ),
  _desktop,
  (
    name: '1440x900 desktop',
    size: Size(1440, 900),
    shell: ShellLayout.sidebar,
    inset: 0,
  ),
  (
    name: '800x600 desktop',
    size: Size(800, 600),
    shell: ShellLayout.sidebar,
    inset: 0,
  ),
];

OpeningLayout _layoutOf(_Cover cover) =>
    OpeningLayout.of(cover.size, cover.shell, cover.inset);

bool _offCover(Offset centre, Size size) =>
    centre.dx > size.width + 80 ||
    centre.dy < -100 ||
    centre.dy > size.height + 100;

void main() {
  test('the gusts run past the flower and off the right of the screen', () {
    final OpeningPlan plan = openingPlan();
    for (final _Cover cover in _covers) {
      final OpeningLayout layout = _layoutOf(cover);
      final OpeningWind wind = openingWind(plan, layout);

      expect(wind.gusts, hasLength(3), reason: cover.name);
      for (int g = 0; g < wind.gusts.length; g++) {
        final OpeningGustPath gust = wind.gusts[g];
        final String where = '${cover.name} gust $g';
        expect(
          gust.line.points.first.dx,
          lessThanOrEqualTo(-100),
          reason: where,
        );
        expect(
          layout.toScreen(gust.line.points.last).dx,
          greaterThan(layout.size.width + 100 * layout.scale),
          reason: where,
        );
        if (cover == _phone || cover == _smallPhone) {
          expect(gust.pace, 1, reason: where);
        }
        if (cover == _landscapePhone) {
          expect(gust.pace, greaterThan(1), reason: where);
        }
        final double paceFrom = gust.exitStart + 120;
        for (double d = 0; d <= gust.line.length; d += 5) {
          expect(
            gust.paced(d),
            closeTo(
              d <= paceFrom ? d : paceFrom + gust.pace * (d - paceFrom),
              1e-9,
            ),
            reason: '$where at $d',
          );
        }
        final OpeningSpan? drawn = gust.drawnAt(plan.total);
        if (drawn != null) {
          expect(
            layout.toScreen(gust.line.pointAt(drawn.start)).dx,
            greaterThan(layout.size.width),
            reason: where,
          );
        }
      }
    }
  });

  test('a gust is drawn at its own speed and no longer than its comet before '
      'anything rides it', () {
    final OpeningPlan plan = openingPlan();
    final double firstShed = plan.sheds.values.reduce(math.min);
    for (final _Cover cover in _covers) {
      final OpeningWind wind = openingWind(plan, _layoutOf(cover));
      for (int g = 0; g < wind.gusts.length; g++) {
        final OpeningGustPath gust = wind.gusts[g];
        for (double t = plan.windStart; t < firstShed; t += _frame) {
          final String where = '${cover.name} gust $g at $t s';
          final OpeningSpan? drawn = gust.drawnAt(t);
          final double travelled = gust.gust.speed * (t - gust.gust.start);
          if (t < gust.gust.start || travelled < 0.6) {
            expect(drawn, isNull, reason: where);
            continue;
          }
          expect(drawn, isNotNull, reason: where);
          expect(
            drawn!.end,
            closeTo(math.min(travelled, gust.line.length), 1e-6),
            reason: where,
          );
          expect(
            drawn.end - drawn.start,
            lessThanOrEqualTo(gust.gust.comet + 1e-6),
            reason: where,
          );
        }
      }
    }
  });

  test(
    'the first gust loops once round the bloom clockwise with its lower part '
    'behind the plant',
    () {
      final OpeningPlan plan = openingPlan();
      for (final _Cover cover in <_Cover>[_phone, _desktop]) {
        final OpeningWind wind = openingWind(plan, _layoutOf(cover));
        final Offset hub = wind.hub;
        final OpeningGustPath first = wind.gusts[0];

        expect(hub.dx, closeTo(66.69, 0.01), reason: cover.name);
        expect(hub.dy, closeTo(79.71, 0.01), reason: cover.name);
        expect(first.loop, isNotNull, reason: cover.name);
        expect(first.behind, isNotNull, reason: cover.name);
        for (final OpeningGustPath other in wind.gusts.skip(1)) {
          expect(other.loop, isNull, reason: cover.name);
          expect(other.behind, isNull, reason: cover.name);
        }
        final OpeningSpan loop = first.loop!;
        final OpeningSpan behind = first.behind!;
        expect(loop.end, closeTo(first.exitStart, 1e-6), reason: cover.name);

        final List<Offset> onLoop = <Offset>[
          for (int k = 0; k < first.line.points.length; k++)
            if (first.line.lengths[k] >= loop.start - 1e-9 &&
                first.line.lengths[k] <= loop.end + 1e-9)
              first.line.points[k],
        ];
        double angleOf(Offset point) =>
            math.atan2(point.dy - hub.dy, (point.dx - hub.dx) / 1.06);
        double radiusOf(Offset point) => math.sqrt(
          math.pow((point.dx - hub.dx) / 1.06, 2) +
              math.pow(point.dy - hub.dy, 2),
        );
        double turned = 0;
        for (int i = 1; i < onLoop.length; i++) {
          double step = angleOf(onLoop[i]) - angleOf(onLoop[i - 1]);
          if (step < -math.pi) {
            step += 2 * math.pi;
          } else if (step > math.pi) {
            step -= 2 * math.pi;
          }
          expect(step, greaterThan(0), reason: '${cover.name} loop point $i');
          turned += step;
        }
        expect(turned, closeTo(2 * math.pi, 0.05), reason: cover.name);
        expect(radiusOf(onLoop.first), closeTo(44, 0.5), reason: cover.name);
        expect(radiusOf(onLoop.last), closeTo(38, 0.5), reason: cover.name);

        final double loopLength = loop.end - loop.start;
        expect(
          behind.start,
          closeTo(loop.start + 0.3 * loopLength, 1e-6),
          reason: cover.name,
        );
        expect(
          behind.end,
          closeTo(loop.start + 0.72 * loopLength, 1e-6),
          reason: cover.name,
        );
        for (int k = 0; k < first.line.points.length; k++) {
          final double along = first.line.lengths[k];
          if (along >= behind.start && along <= behind.end) {
            expect(
              first.line.points[k].dy,
              greaterThan(hub.dy),
              reason: '${cover.name} at $along',
            );
          }
        }
      }
    },
  );

  test('every petal and leaf rides a gust off the screen', () {
    final OpeningPlan plan = openingPlan();
    for (final _Cover cover in _covers) {
      final OpeningLayout layout = _layoutOf(cover);
      final OpeningWind wind = openingWind(plan, layout);

      expect(wind.pieces, hasLength(15), reason: cover.name);
      final Map<OpeningInk, int> petals = <OpeningInk, int>{};
      final Map<OpeningInk, int> leaves = <OpeningInk, int>{};
      for (final OpeningPiece piece in wind.pieces) {
        switch (piece) {
          case OpeningPetalPiece():
            petals.update(piece.part, (int n) => n + 1, ifAbsent: () => 1);
          case OpeningLeafPiece():
            leaves.update(piece.part, (int n) => n + 1, ifAbsent: () => 1);
        }
      }
      expect(petals, <OpeningInk, int>{
        OpeningInk.disc0: 2,
        OpeningInk.disc1: 2,
        OpeningInk.disc2: 2,
        OpeningInk.disc3: 2,
        OpeningInk.disc4: 2,
        OpeningInk.disc5: 3,
      }, reason: cover.name);
      expect(leaves, <OpeningInk, int>{
        OpeningInk.leftLeaf: 1,
        OpeningInk.rightLeaf: 1,
      }, reason: cover.name);

      for (int p = 0; p < wind.pieces.length; p++) {
        final OpeningPiece piece = wind.pieces[p];
        final String where = '${cover.name} piece $p (${piece.part})';
        expect(
          piece.shed,
          greaterThanOrEqualTo(plan.sheds[piece.part]!),
          reason: where,
        );
        expect(piece.ride, isNotNull, reason: where);
        final OpeningRide ride = piece.ride!;
        final OpeningGustPath gust = wind.gusts[ride.gust];
        for (double t = piece.shed; t <= plan.total; t += _frame) {
          final double along = ride.alongAt(t);
          if (t < piece.shed + 0.22 || along > gust.line.length) {
            continue;
          }
          final Offset onLine = layout.toScreen(gust.line.pointAt(along));
          expect(
            (piece.placeAt(t)!.centre - onLine).distance,
            lessThanOrEqualTo(40 * layout.scale),
            reason: '$where at $t s',
          );
        }
        expect(
          _offCover(piece.placeAt(plan.total)!.centre, layout.size),
          isTrue,
          reason: '$where at the end',
        );
      }
    }
  });

  test('a gust tail never passes a piece riding it', () {
    final OpeningPlan plan = openingPlan();
    for (final _Cover cover in _covers) {
      final OpeningWind wind = openingWind(plan, _layoutOf(cover));
      for (int p = 0; p < wind.pieces.length; p++) {
        final OpeningPiece piece = wind.pieces[p];
        final OpeningRide? ride = piece.ride;
        if (ride == null) {
          continue;
        }
        final OpeningGustPath gust = wind.gusts[ride.gust];
        for (double t = piece.shed; t <= plan.total; t += _frame) {
          final double along = ride.alongAt(t);
          if (along > gust.line.length) {
            continue;
          }
          final String where = '${cover.name} piece $p at $t s';
          final OpeningSpan? drawn = gust.drawnAt(t);
          expect(drawn, isNotNull, reason: where);
          expect(
            drawn!.start,
            lessThanOrEqualTo(along - 40 + 1e-6),
            reason: where,
          );
        }
      }
    }
  });
}
