import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

const int _approvedYear = 2026;

const List<(int, int, int, int)> _before = <(int, int, int, int)>[
  (1894886558, 3371568654, 2575557764, 1350441669),
  (1736890677, 550511131, 3235245410, 3094596189),
  (3087238903, 1148642705, 3810861199, 1331790187),
  (1232472762, 160402653, 2596504612, 861879374),
  (3472120049, 3439084568, 3902166708, 94075404),
  (85351380, 1559969733, 2064393687, 4272134791),
  (764781985, 4158758286, 3253982748, 653596615),
  (3236716069, 1869406214, 3367735531, 1922086043),
  (169850305, 2925689524, 2498599858, 1644567227),
  (1551874731, 3510390961, 536492799, 705416716),
  (29510931, 98061641, 3697888665, 2755967420),
  (1170003453, 601743565, 1527954157, 11092394),
];

class _Digest {
  final StringBuffer _out = StringBuffer();

  void number(num v) => _out
    ..write(v)
    ..write(';');

  void flag(bool v) => number(v ? 1 : 0);

  void numbers(Iterable<double> values) {
    for (final double v in values) {
      number(v);
    }
  }

  void offset(Offset p) => numbers(<double>[p.dx, p.dy]);

  void offsets(Iterable<Offset> points) {
    number(points.length);
    for (final Offset p in points) {
      offset(p);
    }
  }

  void rect(Rect r) => numbers(<double>[r.left, r.top, r.right, r.bottom]);

  void colour(Color c) => numbers(<double>[c.a, c.r, c.g, c.b]);

  void rgb(MeadowRgb c) => numbers(<double>[c.red, c.green, c.blue]);

  void ellipse(MeadowEllipse e) {
    offset(e.centre);
    numbers(<double>[e.radiusX, e.radiusY, e.rotation]);
  }

  void geometry(MeadowGeometry g) {
    switch (g) {
      case MeadowOutline(:final List<MeadowSegment> segments):
        number(segments.length);
        for (final MeadowSegment s in segments) {
          number(s.verb.index);
          offset(s.to);
          if (s.control1 case final Offset c) {
            offset(c);
          }
          if (s.control2 case final Offset c) {
            offset(c);
          }
        }
      case MeadowEllipse():
        ellipse(g);
    }
  }

  void shape(MeadowShape s) {
    geometry(s.geometry);
    number(s.role?.index ?? -1);
    if (s.colour case final Color c) {
      colour(c);
    }
    number(s.opacity);
    number(s.strokeWidth ?? -1);
    numbers(s.dash);
    flag(s.rounded);
  }

  void shapes(Iterable<MeadowShape> all) {
    number(all.length);
    for (final MeadowShape s in all) {
      shape(s);
    }
  }

  int get value {
    int hash = 0x811C9DC5;
    for (final int unit in _out.toString().codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash;
  }
}

int _waterDigest(MeadowWater w) {
  final _Digest d = _Digest()
    ..numbers(<double>[
      w.drift,
      w.bendAmplitude,
      w.wiggleAmplitude,
      w.bendPhase,
      w.wigglePhase,
      w.lakeCentreX,
      w.lakeCentreDepth,
      w.lakeRadiusX,
      w.lakeRadiusDepth,
      w.lakeThirdPhase,
      w.lakeFifthPhase,
      ...w.edgePhases,
      w.lakeFarY,
      w.lakeNearY,
      w.lakeLeftX,
      w.lakeRightX,
    ]);
  for (final List<Offset> line in <List<Offset>>[
    w.lakeOutline,
    w.edgeLeft,
    w.edgeRight,
    w.bankLeft,
    w.bankRight,
    w.outerLeft,
    w.outerRight,
    w.innerLeft,
    w.innerRight,
    w.halfLeft,
    w.halfRight,
  ]) {
    d.offsets(line);
  }
  for (final MeadowStreamSample s in w.centreSamples) {
    d
      ..offset(s.point)
      ..numbers(<double>[s.scale, s.depth, s.halfWidth]);
  }
  return d.value;
}

int _forestDigest(MeadowForest f) {
  final _Digest d = _Digest()
    ..numbers(<double>[
      f.wings.leftNear,
      f.wings.leftFar,
      f.wings.rightNear,
      f.wings.rightFar,
      f.wings.phase,
    ]);
  for (final MeadowTree t in f.trees) {
    d
      ..numbers(<double>[t.x, t.y, t.worldX, t.depth, t.height])
      ..flag(t.aspen)
      ..number(t.side)
      ..shapes(t.art);
  }
  final MeadowOldSpruce? spruce = f.oldSpruce;
  if (spruce != null) {
    d
      ..numbers(<double>[
        spruce.x,
        spruce.y,
        spruce.depth,
        spruce.height,
        spruce.width,
      ])
      ..number(spruce.side)
      ..number(spruce.day)
      ..offset(spruce.hive)
      ..offset(spruce.centre)
      ..shapes(spruce.artAtOrigin)
      ..rect(spruce.frameAtOrigin);
  }
  return d.value;
}

int _groundDigest(MeadowGroundDressing g) {
  final _Digest d = _Digest()..number(g.lush);
  for (final MeadowSeasonStop stop in g.season.stops) {
    d
      ..number(stop.offset)
      ..rgb(stop.colour);
  }
  for (final MeadowGradientStop stop in g.groundStops) {
    d
      ..number(stop.offset)
      ..colour(stop.colour);
  }
  d
    ..offsets(g.groundOutline)
    ..shapes(g.mottles)
    ..shapes(g.stones)
    ..shapes(g.reeds)
    ..shapes(g.wetShore)
    ..shapes(g.pebbles)
    ..shapes(g.lakeRipples)
    ..shape(g.farShore)
    ..shapes(g.streamEdges)
    ..ellipse(g.glare);
  for (final MeadowGlint glint in g.glints) {
    d
      ..ellipse(glint.ellipse)
      ..numbers(<double>[glint.period, glint.phase]);
  }
  for (final MeadowRipple ripple in g.ripples) {
    d
      ..ellipse(ripple.ellipse)
      ..flag(ripple.onLake)
      ..numbers(<double>[ripple.period, ripple.phase]);
  }
  for (final MeadowFlowMark flow in g.flows) {
    d
      ..ellipse(flow.ellipse)
      ..numbers(<double>[flow.period, flow.phase]);
  }
  return d.value;
}

int _skyDigest(MeadowSkyDressing s) {
  final _Digest d = _Digest();
  for (final MeadowStar star in s.stars) {
    d
      ..offset(star.centre)
      ..numbers(<double>[star.radius, star.opacity]);
  }
  for (final MeadowCloud cloud in s.clouds) {
    d.rect(cloud.bounds);
    for (final MeadowEllipse puff in cloud.puffs) {
      d.ellipse(puff);
    }
    d.numbers(<double>[cloud.opacity, cloud.period, cloud.phase]);
  }
  d
    ..offsets(s.butterflyHomes)
    ..number(s.milkyWayAngle)
    ..offset(s.shootingStar)
    ..rect(s.lakeMist)
    ..number(s.focusX);
  return d.value;
}

void main() {
  test('the rebalanced meadow keeps its lake, forest, ground and sky', () {
    final MeadowYear year = MeadowYear.build(
      days: const <Day>[],
      entryCounts: const <String, int>{},
      year: _approvedYear,
      today: DateTime(_approvedYear + 1, 3, 1),
    );
    for (int key = 0; key < _before.length; key++) {
      final MeadowTerrain terrain = buildMeadowTerrain(
        seed: meadowSeed((key + 1) * 7919, _approvedYear),
        year: year,
      );
      expect(
        <int>[
          _waterDigest(terrain.water),
          _forestDigest(terrain.forest),
          _groundDigest(terrain.ground),
          _skyDigest(terrain.sky),
        ],
        <int>[
          _before[key].$1,
          _before[key].$2,
          _before[key].$3,
          _before[key].$4,
        ],
        reason: 'key $key',
      );
      expect(terrain.climate.temperature, inInclusiveRange(0, 1));
      final MeadowMountains mountains = terrain.mountains;
      final List<Offset> skyline = terrain.sky.nightClip.first;
      expect(skyline, hasLength(mountains.far.ridge.length + 2));
      for (int i = 0; i < mountains.far.ridge.length; i++) {
        expect(
          skyline[i + 1].dy,
          <double>[
            mountains.far.ridge[i].dy,
            mountains.high.ridge[i].dy,
            mountains.massif.ridge[i].dy,
          ].reduce(math.min),
          reason: 'key $key point $i',
        );
      }
    }
  });
}
