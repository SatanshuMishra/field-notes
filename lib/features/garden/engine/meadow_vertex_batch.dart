import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

const int _mostVertices = 65535;
const int _firstVertices = 512;
const int _clearMask = 0x00ffffff;

final Map<int, Float64List> _unitCircles = <int, Float64List>{};

Float64List _unitCircle(int segments) =>
    _unitCircles[segments] ??= Float64List.fromList(<double>[
      for (int i = 0; i < segments; i++) ...<double>[
        math.cos(i / segments * 2 * math.pi),
        math.sin(i / segments * 2 * math.pi),
      ],
    ]);

final class MeadowVertexBatch {
  Float32List _positions = Float32List(_firstVertices * 2);
  Int32List _colours = Int32List(_firstVertices);
  Uint16List _indices = Uint16List(_firstVertices * 3);
  int _vertexCount = 0;
  int _indexCount = 0;
  Canvas? _canvas;

  void start(Canvas canvas) {
    _canvas = canvas;
    _vertexCount = 0;
    _indexCount = 0;
  }

  void finish() {
    _flush();
    _canvas = null;
  }

  void ellipseBand({
    required Offset centre,
    required Size radii,
    required double halfWidth,
    required double feather,
    required Color colour,
    required int segments,
  }) {
    _reserve(segments * 4, segments * 18);
    final double plateau = math.max(0.0, halfWidth - feather / 2);
    final int peak = colour
        .withValues(alpha: colour.a * math.min(1.0, 2 * halfWidth / feather))
        .toARGB32();
    final int clear = colour.toARGB32() & _clearMask;
    int ring(double by, int argb) => _ring(
      centre,
      radii.width + by,
      radii.height + by,
      1,
      0,
      segments,
      argb,
    );
    final int innerEdge = ring(-plateau - feather, clear);
    final int inner = ring(-plateau, peak);
    final int outer = ring(plateau, peak);
    final int outerEdge = ring(plateau + feather, clear);
    _band(innerEdge, inner, segments);
    _band(inner, outer, segments);
    _band(outer, outerEdge, segments);
  }

  void glow({
    required Offset centre,
    required Size radii,
    required Color colour,
    required int segments,
  }) {
    _reserve(segments + 1, segments * 3);
    final int argb = colour.toARGB32();
    final int middle = _vertex(centre.dx, centre.dy, argb);
    _fan(
      middle,
      _ring(
        centre,
        radii.width,
        radii.height,
        1,
        0,
        segments,
        argb & _clearMask,
      ),
      segments,
    );
  }

  void fleck({
    required Offset centre,
    required Size radii,
    required double angle,
    required double feather,
    required int argb,
    required int segments,
  }) {
    _reserve(segments * 2 + 1, segments * 9);
    final double cos = angle == 0 ? 1 : math.cos(angle);
    final double sin = angle == 0 ? 0 : math.sin(angle);
    final double half = feather / 2;
    final int middle = _vertex(centre.dx, centre.dy, argb);
    final int core = _ring(
      centre,
      radii.width - half,
      radii.height - half,
      cos,
      sin,
      segments,
      argb,
    );
    final int edge = _ring(
      centre,
      radii.width + half,
      radii.height + half,
      cos,
      sin,
      segments,
      argb & _clearMask,
    );
    _fan(middle, core, segments);
    _band(core, edge, segments);
  }

  void disc({
    required Offset centre,
    required double radius,
    required double feather,
    required Color colour,
    required int segments,
  }) {
    _reserve(segments * 2 + 1, segments * 9);
    final double plateau = math.max(0.0, radius - feather / 2);
    final double cover = radius / feather;
    final int peak = colour
        .withValues(alpha: colour.a * math.min(1.0, 3 * cover * cover))
        .toARGB32();
    final int middle = _vertex(centre.dx, centre.dy, peak);
    final int core = _ring(centre, plateau, plateau, 1, 0, segments, peak);
    final int edge = _ring(
      centre,
      plateau + feather,
      plateau + feather,
      1,
      0,
      segments,
      peak & _clearMask,
    );
    _fan(middle, core, segments);
    _band(core, edge, segments);
  }

  int _vertex(double x, double y, int argb) {
    final int at = _vertexCount++;
    _positions
      ..[at * 2] = x
      ..[at * 2 + 1] = y;
    _colours[at] = argb;
    return at;
  }

  int _ring(
    Offset centre,
    double width,
    double height,
    double cos,
    double sin,
    int segments,
    int argb,
  ) {
    final Float64List circle = _unitCircle(segments);
    final double rx = math.max(0.0, width);
    final double ry = math.max(0.0, height);
    final int first = _vertexCount;
    for (int i = 0; i < segments; i++) {
      final double x = rx * circle[i * 2];
      final double y = ry * circle[i * 2 + 1];
      _vertex(
        centre.dx + (cos * x - sin * y),
        centre.dy + (sin * x + cos * y),
        argb,
      );
    }
    return first;
  }

  void _fan(int middle, int rim, int segments) {
    for (int i = 0; i < segments; i++) {
      _triangle(middle, rim + i, rim + (i + 1) % segments);
    }
  }

  void _band(int inner, int outer, int segments) {
    for (int i = 0; i < segments; i++) {
      final int next = (i + 1) % segments;
      _triangle(inner + i, outer + i, outer + next);
      _triangle(inner + i, outer + next, inner + next);
    }
  }

  void _triangle(int a, int b, int c) {
    _indices
      ..[_indexCount] = a
      ..[_indexCount + 1] = b
      ..[_indexCount + 2] = c;
    _indexCount += 3;
  }

  void _reserve(int vertices, int indices) {
    if (_vertexCount + vertices > _mostVertices) {
      _flush();
    }
    final int vertexNeed = _vertexCount + vertices;
    if (vertexNeed > _colours.length) {
      final int room = math.max(vertexNeed, _colours.length * 2);
      _positions = Float32List(room * 2)
        ..setRange(0, _vertexCount * 2, _positions);
      _colours = Int32List(room)..setRange(0, _vertexCount, _colours);
    }
    final int indexNeed = _indexCount + indices;
    if (indexNeed > _indices.length) {
      _indices = Uint16List(math.max(indexNeed, _indices.length * 2))
        ..setRange(0, _indexCount, _indices);
    }
  }

  void _flush() {
    final Canvas? canvas = _canvas;
    if (canvas == null || _indexCount == 0) {
      return;
    }
    final Vertices vertices = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_positions, 0, _vertexCount * 2),
      colors: Int32List.sublistView(_colours, 0, _vertexCount),
      indices: Uint16List.sublistView(_indices, 0, _indexCount),
    );
    try {
      canvas.drawVertices(vertices, BlendMode.dst, Paint());
    } finally {
      vertices.dispose();
    }
    _vertexCount = 0;
    _indexCount = 0;
  }
}
