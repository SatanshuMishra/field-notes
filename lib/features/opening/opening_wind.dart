import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';

import 'opening_art.dart';
import 'opening_easing.dart';
import 'opening_layout.dart';
import 'opening_plan.dart';
import 'opening_pose.dart';

const double _exitPastEdge = 130;
const List<double> _exitShares = <double>[0.3, 0.66];
const List<double> _exitRises = <double>[0.06, 0.19, 0.36];
const int _exitSamples = 48;
const double _paceFrom = 120;
const double _paceReference = 340;
const double _behindFrom = 0.3;
const double _behindTo = 0.72;
const double _trailAfterLift = 230;
const double _tailBehindRider = 40;
const double _shortestDrawn = 0.6;
const double _joinBehindTail = 45;
const double _joinReach = 70;

const int _flightSeed = 23;
const double _petalSpacing = 0.05;
const double _petalJitter = 0.02;
const double _petalSpread = 1.2;
const double _petalFan = 0.9;
const double _petalReach = 0.35;
const double _petalSizeShare = 0.85;
const double _corePetalSizeShare = 0.7;
const double _flipFloor = 0.14;
const double _startDrift = 8;
const double _driftSeconds = 1.2;
const double _joinSeconds = 0.22;

const (double, double) _petalRideSpeed = (0.8, 0.95);
const (double, double) _leafRideSpeed = (0.78, 0.88);
const double _petalDrift = 44;
const double _leafDrift = 24;

const List<OpeningInk> _discInks = <OpeningInk>[
  OpeningInk.disc0,
  OpeningInk.disc1,
  OpeningInk.disc2,
  OpeningInk.disc3,
  OpeningInk.disc4,
  OpeningInk.disc5,
];

const List<OpeningInk> _leafInks = <OpeningInk>[
  OpeningInk.leftLeaf,
  OpeningInk.rightLeaf,
];

class _Flight {
  const _Flight({
    required this.vx,
    required this.vy,
    required this.ax,
    required this.g,
    required this.spin,
    required this.flipW,
    required this.flut,
    required this.flutW,
  });

  final (double, double) vx;
  final (double, double) vy;
  final (double, double) ax;
  final double g;
  final (double, double) spin;
  final (double, double) flipW;
  final (double, double) flut;
  final (double, double) flutW;
}

const _Flight _petalFlight = _Flight(
  vx: (0.55, 0.85),
  vy: (-0.34, -0.08),
  ax: (0.5, 0.9),
  g: 0.24,
  spin: (3, 7),
  flipW: (5, 9),
  flut: (0.006, 0.018),
  flutW: (5, 9),
);

const _Flight _leafFlight = _Flight(
  vx: (0.38, 0.52),
  vy: (-0.2, -0.08),
  ax: (0.35, 0.55),
  g: 0.34,
  spin: (2, 4),
  flipW: (3, 5),
  flut: (0.01, 0.02),
  flutW: (3, 5),
);

class _Motion {
  const _Motion({
    required this.vx,
    required this.vy,
    required this.ax,
    required this.g,
    required this.spin,
    required this.flipW,
    required this.flipP,
    required this.flut,
    required this.flutW,
    required this.flutP,
  });

  factory _Motion.draw(MeadowRandom random, _Flight flight, Size size) {
    double pick((double, double) range) => random.between(range.$1, range.$2);
    final double vx = pick(flight.vx) * size.width;
    final double vy = pick(flight.vy) * size.height;
    final double ax = pick(flight.ax) * size.width;
    final double spinMagnitude = pick(flight.spin);
    final double spin = random.next() < 0.25 ? -spinMagnitude : spinMagnitude;
    final double flipW = pick(flight.flipW);
    final double flipP = (random.next() - 0.5) * 0.6;
    final double flut = pick(flight.flut) * size.height;
    final double flutW = pick(flight.flutW);
    final double flutP = random.next() * 2 * math.pi;
    return _Motion(
      vx: vx,
      vy: vy,
      ax: ax,
      g: flight.g * size.height,
      spin: spin,
      flipW: flipW,
      flipP: flipP,
      flut: flut,
      flutW: flutW,
      flutP: flutP,
    );
  }

  final double vx;
  final double vy;
  final double ax;
  final double g;
  final double spin;
  final double flipW;
  final double flipP;
  final double flut;
  final double flutW;
  final double flutP;
}

class _Pacing {
  const _Pacing({required this.from, required this.pace});

  final double from;
  final double pace;

  double paced(double distance) =>
      distance <= from ? distance : from + pace * (distance - from);

  double unpaced(double along) =>
      along <= from ? along : from + (along - from) / pace;
}

class OpeningRide {
  const OpeningRide._({
    required this.gust,
    required this.from,
    required this.speed,
    required this._shed,
    required this._pacing,
    required this._sideFrom,
    required this._sideTo,
  });

  final int gust;
  final double from;
  final double speed;
  final double _shed;
  final _Pacing _pacing;
  final double _sideFrom;
  final double _sideTo;

  double alongAt(double seconds) =>
      _pacing.paced(from + speed * (seconds - _shed));

  double _holdAt(double seconds) =>
      seconds < _shed ? _pacing.paced(from) : alongAt(seconds);

  double _sideAt(double seconds) =>
      _sideFrom +
      (_sideTo - _sideFrom) *
          openingProgress(seconds - _shed, 0, _driftSeconds);
}

OpeningSpan? _drawn({
  required OpeningGust gust,
  required double length,
  required double exitStart,
  required _Pacing pacing,
  required double lift,
  required Iterable<OpeningRide> riders,
  required double seconds,
}) {
  final double travelled = gust.speed * (seconds - gust.start);
  if (!(travelled > 0)) {
    return null;
  }
  double head = pacing.paced(travelled);
  double tail = head - gust.comet;
  double hold = seconds < lift ? exitStart : double.infinity;
  for (final OpeningRide rider in riders) {
    hold = math.min(hold, rider._holdAt(seconds));
  }
  if (hold.isFinite) {
    if (seconds > lift) {
      tail = math.max(tail, hold - _trailAfterLift);
    }
    tail = math.min(tail, hold - _tailBehindRider);
  }
  head = math.min(head, length);
  tail = math.max(0, tail);
  return head - tail < _shortestDrawn ? null : OpeningSpan(tail, head);
}

class OpeningGustPath {
  OpeningGustPath._({
    required this.gust,
    required this.line,
    required this.exitStart,
    required this._pacing,
    required this._lift,
    required List<OpeningRide> riders,
    this.loop,
    this.behind,
  }) : _riders = List<OpeningRide>.unmodifiable(riders);

  final OpeningGust gust;
  final OpeningPolyline line;
  final double exitStart;
  final OpeningSpan? loop;
  final OpeningSpan? behind;
  final _Pacing _pacing;
  final double _lift;
  final List<OpeningRide> _riders;

  double get pace => _pacing.pace;

  double paced(double distance) => _pacing.paced(distance);

  OpeningSpan? drawnAt(double seconds) => _drawn(
    gust: gust,
    length: line.length,
    exitStart: exitStart,
    pacing: _pacing,
    lift: _lift,
    riders: _riders,
    seconds: seconds,
  );
}

class OpeningPiecePlace {
  const OpeningPiecePlace({
    required this.centre,
    required this.rotation,
    required this.flip,
    required this.age,
  });

  final Offset centre;
  final double rotation;
  final double flip;
  final double age;
}

sealed class OpeningPiece {
  const OpeningPiece._({
    required this.part,
    required this.shed,
    required this.ride,
    required this._start,
    required this._rotation,
    required this._motion,
    required this._rideLine,
    required this._layout,
  });

  final OpeningInk part;
  final double shed;
  final OpeningRide? ride;
  final Offset _start;
  final double _rotation;
  final _Motion _motion;
  final OpeningPolyline? _rideLine;
  final OpeningLayout _layout;

  OpeningPiecePlace? placeAt(double seconds) {
    final double u = seconds - shed;
    if (u < 0) {
      return null;
    }
    final _Motion m = _motion;
    final OpeningRide? riding = ride;
    final OpeningPolyline? line = _rideLine;
    Offset centre;
    if (riding != null && line != null) {
      final double along = riding.alongAt(seconds);
      final Offset direction = line.directionAt(math.min(along, line.length));
      final double side = riding._sideAt(seconds);
      final Offset onLine = _layout.toScreen(
        line.travel(along) + Offset(-direction.dy, direction.dx) * side,
      );
      centre = Offset.lerp(
        _start,
        onLine,
        openingEaseOut(openingProgress(u, 0, _joinSeconds)),
      )!;
    } else {
      centre = Offset(
        _start.dx + m.vx * u + 0.5 * m.ax * u * u,
        _start.dy + m.vy * u + 0.5 * m.g * u * u,
      );
    }
    centre = centre.translate(
      0,
      m.flut * math.sin(m.flutW * u + m.flutP) * math.min(1, 2 * u),
    );
    final double turn = math.cos(m.flipP + m.flipW * u);
    return OpeningPiecePlace(
      centre: centre,
      rotation: _rotation + m.spin * u,
      flip: (turn < 0 ? -1 : 1) * math.max(_flipFloor, turn.abs()),
      age: u,
    );
  }
}

final class OpeningPetalPiece extends OpeningPiece {
  const OpeningPetalPiece._({
    required super.part,
    required super.shed,
    required super.ride,
    required super.start,
    required super.rotation,
    required super.motion,
    required super.rideLine,
    required super.layout,
    required this.startSize,
    required this.alternate,
  }) : super._();

  final double startSize;
  final bool alternate;
}

final class OpeningLeafPiece extends OpeningPiece {
  const OpeningLeafPiece._({
    required super.part,
    required super.shed,
    required super.ride,
    required super.start,
    required super.rotation,
    required super.motion,
    required super.rideLine,
    required super.layout,
    required this.leaf,
  }) : super._();

  final int leaf;
}

class OpeningWind {
  const OpeningWind({
    required this.hub,
    required this.gusts,
    required this.pieces,
  });

  final Offset hub;
  final List<OpeningGustPath> gusts;
  final List<OpeningPiece> pieces;
}

final Expando<(OpeningLayout, OpeningWind)> _built =
    Expando<(OpeningLayout, OpeningWind)>('opening wind');

OpeningWind openingWind(OpeningPlan plan, OpeningLayout layout) {
  final (OpeningLayout, OpeningWind)? cached = _built[plan];
  if (cached != null && cached.$1 == layout) {
    return cached.$2;
  }
  final OpeningWind wind = _buildWind(plan, layout);
  _built[plan] = (layout, wind);
  return wind;
}

typedef _GustDraft = ({
  OpeningGust gust,
  OpeningPolyline line,
  double exitStart,
  _Pacing pacing,
  OpeningSpan? loop,
  OpeningSpan? behind,
});

List<Offset> _exitFor(OpeningLayout layout) {
  final Offset hub = openingGustHub;
  final double endX =
      (layout.size.width - layout.origin.dx) / layout.scale + _exitPastEdge;
  final double span = endX - hub.dx;
  return openingCatmullRom(<Offset>[
    hub,
    Offset(hub.dx + _exitShares[0] * span, hub.dy - _exitRises[0] * span),
    Offset(hub.dx + _exitShares[1] * span, hub.dy - _exitRises[1] * span),
    Offset(endX, hub.dy - _exitRises[2] * span),
  ], _exitSamples);
}

List<_GustDraft> _draftGusts(OpeningPlan plan, OpeningLayout layout) {
  final List<Offset> exit = _exitFor(layout);
  final double loopStart = polylineLength(openingGustEntries[0]);
  return <_GustDraft>[
    for (int i = 0; i < plan.gusts.length; i++)
      _draftGust(plan.gusts[i], openingGustApproaches[i], <Offset>[
        for (final Offset point in exit) point + openingGustExitOffsets[i],
      ], loopStart: i == 0 ? loopStart : null),
  ];
}

_GustDraft _draftGust(
  OpeningGust gust,
  List<Offset> approach,
  List<Offset> exit, {
  required double? loopStart,
}) {
  final OpeningPolyline line = OpeningPolyline(
    openingJoin(<List<Offset>>[approach, exit]),
  );
  final double exitStart = polylineLength(approach);
  final OpeningSpan? loop = loopStart == null
      ? null
      : OpeningSpan(loopStart, exitStart);
  final OpeningSpan? behind = loop == null
      ? null
      : OpeningSpan(
          loop.start + _behindFrom * (loop.end - loop.start),
          loop.start + _behindTo * (loop.end - loop.start),
        );
  return (
    gust: gust,
    line: line,
    exitStart: exitStart,
    pacing: _Pacing(
      from: exitStart + _paceFrom,
      pace: math.max(1, (line.length - exitStart - _paceFrom) / _paceReference),
    ),
    loop: loop,
    behind: behind,
  );
}

typedef _Shed = ({OpeningInk part, int order, double at, int? petal});

OpeningWind _buildWind(OpeningPlan plan, OpeningLayout layout) {
  if (plan.gusts.isEmpty || plan.sheds.isEmpty) {
    return OpeningWind(
      hub: openingGustHub,
      gusts: const <OpeningGustPath>[],
      pieces: const <OpeningPiece>[],
    );
  }
  final List<_GustDraft> drafts = _draftGusts(plan, layout);
  final List<List<OpeningRide>> riders = <List<OpeningRide>>[
    for (int i = 0; i < drafts.length; i++) <OpeningRide>[],
  ];
  final MeadowRandom random = MeadowRandom(_flightSeed);

  final List<_Shed> sheds = <_Shed>[];
  for (int d = 0; d < _discInks.length; d++) {
    final int count = d == _discInks.length - 1 ? 3 : 2;
    final double shed = _shedOf(plan, _discInks[d]);
    for (int j = 0; j < count; j++) {
      sheds.add((
        part: _discInks[d],
        order: sheds.length,
        at: shed + _petalSpacing * j + _petalJitter * random.next(),
        petal: j,
      ));
    }
  }
  for (final OpeningInk leaf in _leafInks) {
    sheds.add((
      part: leaf,
      order: sheds.length,
      at: _shedOf(plan, leaf),
      petal: null,
    ));
  }
  sheds.sort(
    (_Shed a, _Shed b) =>
        a.at != b.at ? a.at.compareTo(b.at) : a.order.compareTo(b.order),
  );

  OpeningRide? rideFrom(
    Offset plantPoint,
    double at,
    double drift,
    (double, double) speedShare,
  ) {
    final ({int gust, double along})? near = _nearest(
      drafts,
      riders,
      plan.lift,
      plantPoint,
      at,
    );
    if (near == null) {
      return null;
    }
    final _GustDraft draft = drafts[near.gust];
    final OpeningRide ride = OpeningRide._(
      gust: near.gust,
      from: draft.pacing.unpaced(near.along),
      speed: draft.gust.speed * random.between(speedShare.$1, speedShare.$2),
      shed: at,
      pacing: draft.pacing,
      sideFrom: (random.next() - 0.5) * _startDrift,
      sideTo: (random.next() - 0.5) * drift,
    );
    riders[near.gust].add(ride);
    return ride;
  }

  final List<OpeningPiece> pieces = <OpeningPiece>[];
  for (final _Shed shed in sheds) {
    final double at = shed.at;
    final OpeningPose pose = OpeningPose.of(openingBendAt(plan, at), at);
    final int? petal = shed.petal;
    if (petal == null) {
      final int leaf = _leafInks.indexOf(shed.part);
      final Offset plantPoint = pose.leaf(leaf, openingLeafCentres[leaf]);
      final OpeningRide? ride = rideFrom(
        plantPoint,
        at,
        _leafDrift,
        _leafRideSpeed,
      );
      pieces.add(
        OpeningLeafPiece._(
          part: shed.part,
          shed: at,
          ride: ride,
          start: layout.toScreen(plantPoint),
          rotation: pose.leafDegrees[leaf] * math.pi / 180,
          motion: _Motion.draw(random, _leafFlight, layout.size),
          rideLine: ride == null ? null : drafts[ride.gust].line,
          layout: layout,
          leaf: leaf,
        ),
      );
      continue;
    }
    final int d = openingDiscIndex(shed.part);
    final BloomDisc disc = openingDiscs[d];
    final bool core = d == openingDiscs.length - 1;
    final int count = core ? 3 : 2;
    final double angle =
        math.atan2(
          disc.cy - openingCoreCentre.dy,
          disc.cx - openingCoreCentre.dx + 0.001,
        ) +
        (random.next() - 0.5) * _petalSpread +
        (petal - (count - 1) / 2) * _petalFan;
    final double spin = openingHeadSpinAt(plan, at);
    final Offset plantPoint = pose.head(
      Offset(
        disc.cx + math.cos(angle) * _petalReach * disc.r,
        disc.cy + math.sin(angle) * _petalReach * disc.r,
      ),
      spinDegrees: spin,
    );
    final bool alternate = random.next() < 0.5;
    final OpeningRide? ride = rideFrom(
      plantPoint,
      at,
      _petalDrift,
      _petalRideSpeed,
    );
    pieces.add(
      OpeningPetalPiece._(
        part: shed.part,
        shed: at,
        ride: ride,
        start: layout.toScreen(plantPoint),
        rotation:
            angle + math.pi / 2 + (pose.headDegrees + spin) * math.pi / 180,
        motion: _Motion.draw(random, _petalFlight, layout.size),
        rideLine: ride == null ? null : drafts[ride.gust].line,
        layout: layout,
        startSize:
            disc.r *
            2 *
            layout.scale *
            (core ? _corePetalSizeShare : _petalSizeShare),
        alternate: alternate,
      ),
    );
  }

  return OpeningWind(
    hub: openingGustHub,
    gusts: List<OpeningGustPath>.unmodifiable(<OpeningGustPath>[
      for (int i = 0; i < drafts.length; i++)
        OpeningGustPath._(
          gust: drafts[i].gust,
          line: drafts[i].line,
          exitStart: drafts[i].exitStart,
          pacing: drafts[i].pacing,
          lift: plan.lift,
          riders: riders[i],
          loop: drafts[i].loop,
          behind: drafts[i].behind,
        ),
    ]),
    pieces: List<OpeningPiece>.unmodifiable(pieces),
  );
}

({int gust, double along})? _nearest(
  List<_GustDraft> drafts,
  List<List<OpeningRide>> riders,
  double lift,
  Offset plantPoint,
  double seconds,
) {
  ({int gust, double along, double distance})? best;
  for (int g = 0; g < drafts.length; g++) {
    final _GustDraft draft = drafts[g];
    final OpeningSpan? span = _drawn(
      gust: draft.gust,
      length: draft.line.length,
      exitStart: draft.exitStart,
      pacing: draft.pacing,
      lift: lift,
      riders: riders[g],
      seconds: seconds,
    );
    if (span == null) {
      continue;
    }
    final OpeningPolyline line = draft.line;
    for (int k = 0; k < line.points.length; k++) {
      final double along = line.lengths[k];
      if (along < span.start + _joinBehindTail || along > span.end) {
        continue;
      }
      final double distance = (line.points[k] - plantPoint).distance;
      if (best == null || distance < best.distance) {
        best = (gust: g, along: along, distance: distance);
      }
    }
  }
  return best != null && best.distance < _joinReach
      ? (gust: best.gust, along: best.along)
      : null;
}

double _shedOf(OpeningPlan plan, OpeningInk ink) =>
    plan.sheds[ink] ??
    (throw StateError('The moving plan sheds no time for $ink.'));
