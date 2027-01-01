import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_snow_rim.dart';
import 'package:flutter/foundation.dart';

const double _litCell = 48;
const double _swayReach = 24;
const BlendMode meadowTintMode = BlendMode.dstATop;

typedef _Columns = ({int first, int end});

_Columns _columnsIn(Rect rect, int columns, Rect? visible) {
  if (visible == null) {
    return (first: 0, end: columns);
  }
  final double width = rect.width / columns;
  return (
    first: ((visible.left - _swayReach - rect.left) / width).floor().clamp(
      0,
      columns,
    ),
    end: ((visible.right + _swayReach - rect.left) / width).ceil().clamp(
      0,
      columns,
    ),
  );
}

class MeadowLitPiece {
  MeadowLitPiece(
    this.piece, {
    required this.order,
    this.turns = false,
    this.rim,
  }) : _columns = math.max(1, (piece.rect.width / _litCell).ceil()),
       _rows = math.max(1, (piece.rect.height / _litCell).ceil());

  final MeadowMask piece;
  final double order;
  final bool turns;
  final MeadowSnowRim? rim;
  final int _columns;
  final int _rows;
  late final _LitCells _cells = _LitCells(
    piece,
    _columns,
    _rows,
    joins: !turns,
  );
  late final _LitMesh _mesh = _LitMesh(piece, _columns, _rows);
  late final _SnowMesh? _snow = switch (rim) {
    final MeadowSnowRim rim when !rim.isEmpty => _SnowMesh(rim),
    _ => null,
  };

  void draw(
    Canvas canvas,
    MeadowLight light, {
    required ImageShader Function(Image image) shaderOf,
    double opacity = 1,
    MeadowSeasonShift shift = MeadowSeasonShift.identity,
    double snow = 0,
    Float64List? matrix,
    Rect? visible,
  }) {
    final _Columns columns = _columnsIn(piece.rect, _columns, visible);
    if (columns.first >= columns.end) {
      return;
    }
    canvas.save();
    if (matrix != null) {
      canvas.transform(matrix);
    }
    if (snow > 0) {
      _snow?.draw(canvas, light, opacity, snow, piece.rect);
    }
    if (shift.isIdentity) {
      _mesh.draw(canvas, light, opacity, shaderOf(piece.image), columns);
    } else {
      _cells.draw(canvas, light, opacity, shift, columns);
    }
    canvas.restore();
  }

  void dispose() {
    _mesh.dispose();
    _snow?.dispose();
  }
}

class _LitSpan {
  const _LitSpan(this.source, this.target, this.paint);

  final Rect source;
  final Rect target;
  final Paint paint;
}

class _LitCells {
  _LitCells(this.piece, this.columns, this.rows, {required this.joins});

  final MeadowMask piece;
  final int columns;
  final int rows;
  final bool joins;
  MeadowLight? _light;
  MeadowSeasonShift? _shift;
  double _opacity = 1;
  _Columns _seen = (first: 0, end: 0);
  List<MeadowTint> _tints = const <MeadowTint>[];
  List<_LitSpan> _spans = const <_LitSpan>[];

  void draw(
    Canvas canvas,
    MeadowLight light,
    double opacity,
    MeadowSeasonShift shift,
    _Columns seen,
  ) {
    final bool moved = seen != _seen;
    _seen = seen;
    final bool relit = moved || _light?.shadesLike(light, piece.rect) != true;
    final List<MeadowTint> tints = relit ? _tintsIn(light, seen) : _tints;
    final bool same =
        !moved &&
        opacity == _opacity &&
        (identical(shift, _shift) || shift == _shift) &&
        (!relit || _sameTints(tints));
    if (!same) {
      _spans = _spansOf(tints, seen, opacity, shift);
      _tints = tints;
      _shift = shift;
      _opacity = opacity;
    }
    if (relit) {
      _light = light;
    }
    for (final _LitSpan span in _spans) {
      canvas.drawImageRect(piece.image, span.source, span.target, span.paint);
    }
  }

  bool _sameTints(List<MeadowTint> tints) {
    if (tints.length != _tints.length) {
      return false;
    }
    for (int i = 0; i < tints.length; i++) {
      if (!tints[i].sameAs(_tints[i])) {
        return false;
      }
    }
    return true;
  }

  List<MeadowTint> _tintsIn(MeadowLight light, _Columns seen) {
    final Rect rect = piece.rect;
    final double width = rect.width / columns;
    final double height = rect.height / rows;
    return List<MeadowTint>.unmodifiable(<MeadowTint>[
      for (int row = 0; row < rows; row++)
        for (int column = seen.first; column < seen.end; column++)
          light.onLand(
            Offset(
              rect.left + width * (column + 0.5),
              rect.top + height * (row + 0.5),
            ),
          ),
    ]);
  }

  List<_LitSpan> _spansOf(
    List<MeadowTint> tints,
    _Columns seen,
    double opacity,
    MeadowSeasonShift shift,
  ) {
    final int across = seen.end - seen.first;
    if (tints.every((MeadowTint tint) => tint.sameAs(tints.first))) {
      return <_LitSpan>[
        _span(seen.first, seen.end, 0, rows, tints.first, opacity, shift),
      ];
    }
    final List<_LitSpan> spans = <_LitSpan>[];
    for (int row = 0; row < rows; row++) {
      int first = 0;
      while (first < across) {
        final MeadowTint tint = tints[row * across + first];
        int end = first + 1;
        while (joins &&
            end < across &&
            tints[row * across + end].sameAs(tint)) {
          end++;
        }
        spans.add(
          _span(
            seen.first + first,
            seen.first + end,
            row,
            row + 1,
            tint,
            opacity,
            shift,
          ),
        );
        first = end;
      }
    }
    return List<_LitSpan>.unmodifiable(spans);
  }

  _LitSpan _span(
    int left,
    int right,
    int top,
    int bottom,
    MeadowTint tint,
    double opacity,
    MeadowSeasonShift shift,
  ) {
    final Rect rect = piece.rect;
    final double sourceWidth = piece.image.width / columns;
    final double sourceHeight = piece.image.height / rows;
    final double width = rect.width / columns;
    final double height = rect.height / rows;
    return _LitSpan(
      Rect.fromLTRB(
        sourceWidth * left,
        sourceHeight * top,
        sourceWidth * right,
        sourceHeight * bottom,
      ),
      Rect.fromLTRB(
        rect.left + width * left,
        rect.top + height * top,
        rect.left + width * right,
        rect.top + height * bottom,
      ),
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0))
        ..filterQuality = FilterQuality.low
        ..isAntiAlias = false
        ..colorFilter = meadowLitShift(shift, tint).filter,
    );
  }
}

class _LitMesh {
  _LitMesh(this.piece, this.columns, this.rows);

  final MeadowMask piece;
  final int columns;
  final int rows;
  MeadowLight? _light;
  Int32List? _colours;
  Vertices? _vertices;
  _Columns _seen = (first: 0, end: 0);
  Float32List _positions = Float32List(0);
  Float32List _texture = Float32List(0);
  Uint16List _indices = Uint16List(0);

  void draw(
    Canvas canvas,
    MeadowLight light,
    double opacity,
    ImageShader shader,
    _Columns seen,
  ) {
    if (seen != _seen) {
      _look(seen);
    }
    canvas.drawVertices(
      _verticesIn(light),
      meadowTintMode,
      Paint()
        ..shader = shader
        ..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0)),
    );
  }

  void dispose() {
    _vertices?.dispose();
    _vertices = null;
    _light = null;
    _colours = null;
  }

  void _look(_Columns seen) {
    dispose();
    _seen = seen;
    _positions = _grid(piece.rect.topLeft, piece.rect.size);
    _texture = _grid(
      Offset.zero,
      Size(piece.image.width.toDouble(), piece.image.height.toDouble()),
    );
    _indices = meadowGridIndices(seen.end - seen.first, rows, 1);
  }

  Vertices _verticesIn(MeadowLight light) {
    final Vertices? held = _vertices;
    if (held != null && _light?.shadesLike(light, piece.rect) == true) {
      return held;
    }
    _light = light;
    final Int32List colours = Int32List.fromList(<int>[
      for (int i = 0; i < _positions.length; i += 2)
        light.onLand(Offset(_positions[i], _positions[i + 1])).atop.toARGB32(),
    ]);
    if (held != null && listEquals(colours, _colours)) {
      return held;
    }
    held?.dispose();
    _colours = colours;
    return _vertices = Vertices.raw(
      VertexMode.triangles,
      _positions,
      textureCoordinates: _texture,
      colors: colours,
      indices: _indices,
    );
  }

  Float32List _grid(Offset origin, Size size) => Float32List.fromList(<double>[
    for (int row = 0; row <= rows; row++)
      for (int column = _seen.first; column <= _seen.end; column++) ...<double>[
        origin.dx + size.width * column / columns,
        origin.dy + size.height * row / rows,
      ],
  ]);
}

class _SnowMesh {
  _SnowMesh(this.rim);

  final MeadowSnowRim rim;
  MeadowLight? _light;
  double _depth = 0;
  double _opacity = 1;
  Vertices? _vertices;

  void draw(
    Canvas canvas,
    MeadowLight light,
    double opacity,
    double depth,
    Rect area,
  ) {
    final Vertices? held = _vertices;
    if (held == null ||
        depth != _depth ||
        opacity != _opacity ||
        _light?.shadesLike(light, area) != true) {
      held?.dispose();
      _vertices = _raised(light, opacity, depth);
      _light = light;
      _depth = depth;
      _opacity = opacity;
    }
    canvas.drawVertices(_vertices!, BlendMode.dst, Paint());
  }

  void dispose() {
    _vertices?.dispose();
    _vertices = null;
    _light = null;
  }

  Vertices _raised(MeadowLight light, double opacity, double depth) {
    final Float32List places = Float32List.fromList(rim.places);
    final Int32List colours = Int32List(rim.corners);
    for (int i = 0; i < rim.corners; i += 2) {
      final Color lit = light
          .onLand(Offset(places[i * 2], places[i * 2 + 1]))
          .onColour(meadowSnowLight);
      colours[i] = lit
          .withValues(alpha: lit.a * opacity.clamp(0.0, 1.0))
          .toARGB32();
      colours[i + 1] = colours[i];
      places[i * 2 + 3] -= rim.lifts[i + 1] * depth;
    }
    return Vertices.raw(
      VertexMode.triangles,
      places,
      colors: colours,
      indices: rim.indices,
    );
  }
}

Uint16List meadowGridIndices(int columns, int rows, int grids) {
  final int corners = (columns + 1) * (rows + 1);
  return Uint16List.fromList(<int>[
    for (int grid = 0; grid < grids; grid++)
      for (int row = 0; row < rows; row++)
        for (int column = 0; column < columns; column++)
          ..._cellIndices(
            grid * corners + row * (columns + 1) + column,
            columns + 1,
          ),
  ]);
}

List<int> _cellIndices(int corner, int stride) => <int>[
  corner,
  corner + 1,
  corner + stride + 1,
  corner,
  corner + stride + 1,
  corner + stride,
];
