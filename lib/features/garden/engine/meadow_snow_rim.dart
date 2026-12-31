import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/design/flowers/bloom_part.dart';
import 'package:field_notes/design/flowers/bloom_part_painter.dart';
import 'package:field_notes/design/flowers/garden_plant_spec.dart';
import 'package:field_notes/features/garden/scene/meadow_mountains.dart';
import 'package:field_notes/features/garden/scene/meadow_plant_art.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:flutter/foundation.dart';

const double _steepest = 0.24;
const double _petalDetail = 0.9;
const double _treeDetail = 0.2;
const double _treeInk = 0.4;
const double _arcStep = 2.4;
const int _curveSteps = 6;
const int _ovalSteps = 16;
const double _degrees = math.pi / 180;
const double _treeSnowShare = 0.022;
const double meadowBloomSnowDepth = 2.4;
const double meadowSnowTuck = 0.5;

double meadowTreeSnowDepth(double foot) =>
    _treeSnowShare * math.max(1, foot - meadowHorizonY);

@immutable
class MeadowSnowEdge {
  MeadowSnowEdge(
    this.points, {
    required this.closed,
    this.reach = 0,
    this.solid = false,
  }) : bounds = _boundsOf(points);

  final List<Offset> points;
  final bool closed;
  final double reach;
  final bool solid;
  final Rect bounds;

  late final double area = closed ? _areaOf(points) : 0;

  MeadowSnowEdge moved(Offset Function(Offset point) move, double scale) =>
      MeadowSnowEdge(
        <Offset>[for (final Offset point in points) move(point)],
        closed: closed,
        reach: reach * scale,
        solid: solid,
      );

  bool holds(Offset point) {
    if (!closed || !bounds.contains(point)) {
      return false;
    }
    bool inside = false;
    Offset before = points.last;
    for (final Offset at in points) {
      if ((at.dy > point.dy) != (before.dy > point.dy) &&
          point.dx <
              (before.dx - at.dx) * (point.dy - at.dy) / (before.dy - at.dy) +
                  at.dx) {
        inside = !inside;
      }
      before = at;
    }
    return inside;
  }
}

class MeadowSnowRim {
  MeadowSnowRim._(this.places, this.lifts, this.indices, this.inside);

  factory MeadowSnowRim.over(
    List<MeadowSnowEdge> edges, {
    required double depth,
  }) {
    final List<double> places = <double>[];
    final List<double> lifts = <double>[];
    final List<int> indices = <int>[];
    for (final MeadowSnowEdge edge in edges) {
      final double lift = 1 + edge.reach / depth;
      final int sides = edge.closed
          ? edge.points.length
          : edge.points.length - 1;
      bool joined = false;
      for (int i = 0; i < sides; i++) {
        final Offset a = edge.points[i];
        final Offset b = edge.points[(i + 1) % edge.points.length];
        if (!_catches(edge, a, b) || _covered(edges, edge, a, b, depth)) {
          joined = false;
          continue;
        }
        if (!joined) {
          _lay(places, lifts, a, lift);
        }
        _lay(places, lifts, b, lift);
        final int last = lifts.length;
        indices.addAll(<int>[
          last - 4,
          last - 3,
          last - 1,
          last - 4,
          last - 1,
          last - 2,
        ]);
        joined = true;
      }
    }
    return MeadowSnowRim._(
      Float32List.fromList(places),
      Float32List.fromList(lifts),
      Uint16List.fromList(indices),
      _insideOf(edges),
    );
  }

  final Float32List places;
  final Float32List lifts;
  final Uint16List indices;
  final Offset? inside;

  int get corners => lifts.length;

  bool get isEmpty => indices.isEmpty;
}

void _lay(List<double> places, List<double> lifts, Offset at, double lift) {
  places.addAll(<double>[at.dx, at.dy + meadowSnowTuck, at.dx, at.dy]);
  lifts.addAll(<double>[0, lift]);
}

bool _catches(MeadowSnowEdge edge, Offset a, Offset b) {
  final Offset along = b - a;
  final double length = along.distance;
  if (length == 0 || along.dx.abs() < _steepest * length) {
    return false;
  }
  return !edge.closed || along.dx * edge.area > 0;
}

bool _covered(
  List<MeadowSnowEdge> edges,
  MeadowSnowEdge own,
  Offset a,
  Offset b,
  double depth,
) {
  final Offset middle = (a + b) / 2;
  final Offset low = middle.translate(0, -own.reach - depth * 0.25);
  final Offset high = middle.translate(0, -own.reach - depth);
  return edges.any((MeadowSnowEdge edge) => edge.holds(low)) &&
      edges.any((MeadowSnowEdge edge) => edge.holds(high));
}

Offset? _insideOf(List<MeadowSnowEdge> edges) {
  Offset? best;
  double most = 0;
  for (final MeadowSnowEdge edge in edges) {
    final double area = edge.area.abs();
    if (!edge.solid || area <= most) {
      continue;
    }
    final Offset middle =
        edge.points.reduce((Offset a, Offset b) => a + b) /
        edge.points.length.toDouble();
    if (edge.holds(middle)) {
      best = middle;
      most = area;
    }
  }
  return best;
}

final Expando<List<MeadowSnowEdge>> _headEdges = Expando<List<MeadowSnowEdge>>(
  'meadow snow head edges',
);

List<MeadowSnowEdge> meadowPlantEdges(MeadowPlantArt art) =>
    List<MeadowSnowEdge>.unmodifiable(<MeadowSnowEdge>[
      for (final MeadowPlantLayer layer in art.layers)
        for (final MeadowSnowEdge edge in switch (layer) {
          MeadowPlantShape(:final BloomPart part) => _edgesOf(part, 0),
          MeadowHeadPlacement(:final List<BloomPart> parts) =>
            _headEdges[parts] ??= List<MeadowSnowEdge>.unmodifiable(
              <MeadowSnowEdge>[
                for (final BloomPart part in parts)
                  ..._edgesOf(part, gardenPlantSpecFor(layer.kind).strokeWidth),
              ],
            ),
        })
          layer.transform.isIdentity
              ? edge
              : edge.moved(layer.transform.apply, layer.transform.scale),
    ]);

List<MeadowSnowEdge> meadowTreeEdges(
  Iterable<MeadowShape> shapes, {
  Offset at = Offset.zero,
}) => List<MeadowSnowEdge>.unmodifiable(<MeadowSnowEdge>[
  for (final MeadowShape shape in shapes)
    if (shape.opacity == 1 && !shape.isStroke)
      for (final (List<Offset> points, bool closed) in _outlinesOf(
        shape.geometry,
      ))
        if (closed && points.length > 2)
          MeadowSnowEdge(
            _thinned(<Offset>[
              for (final Offset point in points) point + at,
            ], _treeDetail),
            closed: true,
            reach: _treeInk,
            solid: true,
          ),
]);

List<(List<Offset>, bool)> _outlinesOf(MeadowGeometry geometry) =>
    switch (geometry) {
      MeadowEllipse() => <(List<Offset>, bool)>[
        (
          _oval(
            geometry.centre,
            Size(geometry.radiusX, geometry.radiusY),
            geometry.rotation,
            geometry.centre,
          ),
          true,
        ),
      ],
      MeadowOutline(:final List<MeadowSegment> segments) => _flat(segments),
    };

List<(List<Offset>, bool)> _flat(List<MeadowSegment> segments) {
  final List<(List<Offset>, bool)> outlines = <(List<Offset>, bool)>[];
  List<Offset> points = <Offset>[];
  void end({required bool closed}) {
    if (points.length > 1) {
      outlines.add((points, closed));
    }
    points = <Offset>[];
  }

  for (final MeadowSegment segment in segments) {
    switch (segment.verb) {
      case MeadowVerb.move:
        end(closed: false);
        points.add(segment.to);
      case MeadowVerb.line:
        points.add(segment.to);
      case MeadowVerb.quad:
        _bend(points, segment.control1!, segment.control1!, segment.to, 2);
      case MeadowVerb.cubic:
        _bend(points, segment.control1!, segment.control2!, segment.to, 3);
      case MeadowVerb.close:
        end(closed: true);
    }
  }
  end(closed: false);
  return outlines;
}

List<MeadowSnowEdge> _edgesOf(BloomPart part, double strokeWidth) {
  final double reach = (part.strokeWidth ?? strokeWidth) / 2;
  final bool solid = part.fill?.a == 1;
  MeadowSnowEdge edge(List<Offset> points, {required bool closed}) =>
      MeadowSnowEdge(
        _thinned(points, _petalDetail),
        closed: closed,
        reach: reach,
        solid: solid,
      );
  return switch (part) {
    BloomDisc() => <MeadowSnowEdge>[
      edge(
        _oval(
          Offset(part.cx, part.cy),
          Size(part.r, part.r),
          0,
          Offset(part.cx, part.cy),
        ),
        closed: true,
      ),
    ],
    BloomOval() => <MeadowSnowEdge>[
      edge(
        _oval(
          Offset(part.cx, part.cy),
          Size(part.rx, part.ry),
          part.rotationDeg,
          Offset(part.pivotX, part.pivotY),
        ),
        closed: true,
      ),
    ],
    BloomOvalRing() => <MeadowSnowEdge>[
      for (int i = 0; i < part.count; i++)
        edge(
          _oval(
            Offset(part.cx, part.cy),
            Size(part.rx, part.ry),
            part.startDeg + part.stepDeg * i,
            Offset(part.pivotX, part.pivotY),
          ),
          closed: true,
        ),
    ],
    BloomShape() => <MeadowSnowEdge>[
      for (final List<Offset> points in _contoursOf(part))
        if (points.length > 1)
          edge(points, closed: part.close && points.length > 2),
    ],
  };
}

List<List<Offset>> _contoursOf(BloomShape shape) {
  if (shape.commands.any((BloomCmd command) => command is BloomArcTo)) {
    return <List<Offset>>[
      for (final PathMetric metric in bloomShapePath(shape).computeMetrics())
        <Offset>[
          for (
            int i = 0, steps = math.max(2, (metric.length / _arcStep).ceil());
            i <= steps;
            i++
          )
            metric.getTangentForOffset(metric.length * i / steps)!.position,
        ],
    ];
  }
  final List<List<Offset>> contours = <List<Offset>>[<Offset>[]];
  for (final BloomCmd command in shape.commands) {
    switch (command) {
      case BloomMoveTo(:final double x, :final double y):
        contours.add(<Offset>[Offset(x, y)]);
      case BloomLineTo(:final double x, :final double y):
        contours.last.add(Offset(x, y));
      case BloomQuadTo():
        final Offset control = Offset(command.cx, command.cy);
        _bend(contours.last, control, control, Offset(command.x, command.y), 2);
      case BloomCubicTo():
        _bend(
          contours.last,
          Offset(command.c1x, command.c1y),
          Offset(command.c2x, command.c2y),
          Offset(command.x, command.y),
          3,
        );
      case BloomArcTo():
        break;
    }
  }
  return contours;
}

void _bend(
  List<Offset> points,
  Offset first,
  Offset second,
  Offset to,
  int order,
) {
  final Offset from = points.isEmpty ? Offset.zero : points.last;
  for (int i = 1; i <= _curveSteps; i++) {
    final double t = i / _curveSteps;
    final double u = 1 - t;
    points.add(
      order == 2
          ? from * (u * u) + first * (2 * u * t) + to * (t * t)
          : from * (u * u * u) +
                first * (3 * u * u * t) +
                second * (3 * u * t * t) +
                to * (t * t * t),
    );
  }
}

List<Offset> _oval(Offset centre, Size radii, double degrees, Offset pivot) {
  final double cos = math.cos(degrees * _degrees);
  final double sin = math.sin(degrees * _degrees);
  return <Offset>[
    for (int i = 0; i < _ovalSteps; i++)
      _around(
        centre +
            Offset(
              math.cos(i / _ovalSteps * 2 * math.pi) * radii.width,
              math.sin(i / _ovalSteps * 2 * math.pi) * radii.height,
            ),
        pivot,
        cos,
        sin,
      ),
  ];
}

Offset _around(Offset point, Offset pivot, double cos, double sin) {
  final Offset from = point - pivot;
  return pivot +
      Offset(from.dx * cos - from.dy * sin, from.dx * sin + from.dy * cos);
}

List<Offset> _thinned(List<Offset> points, double detail) {
  if (points.length < 4) {
    return points;
  }
  final List<bool> kept = List<bool>.filled(points.length, false)
    ..first = true
    ..last = true;
  final List<(int, int)> spans = <(int, int)>[(0, points.length - 1)];
  while (spans.isNotEmpty) {
    final (int from, int to) = spans.removeLast();
    double furthest = detail;
    int? turn;
    for (int i = from + 1; i < to; i++) {
      final double away = _distance(points[i], points[from], points[to]);
      if (away > furthest) {
        furthest = away;
        turn = i;
      }
    }
    if (turn != null) {
      kept[turn] = true;
      spans
        ..add((from, turn))
        ..add((turn, to));
    }
  }
  return List<Offset>.unmodifiable(<Offset>[
    for (int i = 0; i < points.length; i++)
      if (kept[i]) points[i],
  ]);
}

double _distance(Offset point, Offset a, Offset b) {
  final Offset along = b - a;
  final double square = along.distanceSquared;
  if (square == 0) {
    return (point - a).distance;
  }
  final Offset from = point - a;
  final double t = ((from.dx * along.dx + from.dy * along.dy) / square).clamp(
    0.0,
    1.0,
  );
  return (from - along * t).distance;
}

double _areaOf(List<Offset> points) {
  double sum = 0;
  Offset before = points.last;
  for (final Offset at in points) {
    sum += before.dx * at.dy - before.dy * at.dx;
    before = at;
  }
  return sum / 2;
}

Rect _boundsOf(List<Offset> points) {
  double left = double.infinity;
  double top = double.infinity;
  double right = double.negativeInfinity;
  double bottom = double.negativeInfinity;
  for (final Offset point in points) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}
