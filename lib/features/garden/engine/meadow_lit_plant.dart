import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_piece.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_snow_rim.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:flutter/foundation.dart';

const int meadowFleckSegments = 8;
const int _cells = 2;
const int _corners = (_cells + 1) * (_cells + 1);
const int _mostCorners = 65535;
const int _firstCorners = 1024;
const int _rimsPerStep = 24;
const double _reachMargin = 8;
const double _reachShare = 0.3;

final Uint16List _grid = meadowGridIndices(_cells, _cells, 1);

@immutable
class MeadowPlantPose {
  const MeadowPlantPose({
    required this.look,
    required this.light,
    required this.placement,
    required this.grown,
    required this.opacity,
    this.snow = 0,
  });

  final MeadowLitPlant look;
  final MeadowLight light;
  final RSTransform placement;
  final double grown;
  final double opacity;
  final double snow;
}

class MeadowLitPlant {
  MeadowLitPlant(
    this.plant,
    this.sprite, {
    required this._rest,
    this.rim,
    required this.order,
  });

  final MeadowPlant plant;
  final MeadowPlantSprite sprite;
  final double order;
  final RSTransform _rest;
  final MeadowPlantRim? rim;
  MeadowLight? _light;
  Int32List _colours = Int32List(_corners);
  Int32List _snowColours = Int32List(_corners);

  late final Float32List _spots = Float32List.fromList(<double>[
    for (int row = 0; row <= _cells; row++)
      for (int column = 0; column <= _cells; column++) ...<double>[
        sprite.source.width * column / _cells,
        sprite.source.height * row / _cells,
      ],
  ]);
  late final Float32List texture = Float32List.fromList(<double>[
    for (int i = 0; i < _spots.length; i += 2) ...<double>[
      sprite.source.left + _spots[i],
      sprite.source.top + _spots[i + 1],
    ],
  ]);
  late final Rect _area = Rect.fromLTWH(
    _rest.tx,
    _rest.ty,
    sprite.source.width * _rest.scos,
    sprite.source.height * _rest.scos,
  );

  late final Rect _reach = _area.inflate(
    _reachMargin + _area.longestSide * _reachShare,
  );

  bool isIn(Rect visible) => _reach.overlaps(visible);

  Int32List coloursIn(MeadowLight light) {
    _light = _litBy(light);
    return _colours;
  }

  Int32List snowIn(MeadowLight light) {
    _light = _litBy(light);
    return _snowColours;
  }

  MeadowLight _litBy(MeadowLight light) {
    final MeadowLight? held = _light;
    if (held != null && held.shadesLike(light, _area)) {
      return held;
    }
    final List<MeadowTint> tints = <MeadowTint>[
      for (int i = 0; i < _spots.length; i += 2)
        light.at(
          Offset(
            _rest.tx + _rest.scos * _spots[i],
            _rest.ty + _rest.scos * _spots[i + 1],
          ),
        ),
    ];
    _colours = Int32List.fromList(<int>[
      for (final MeadowTint tint in tints) tint.atop.toARGB32(),
    ]);
    _snowColours = Int32List.fromList(<int>[
      for (final MeadowTint tint in tints)
        tint.onColour(meadowSnowLight).toARGB32(),
    ]);
    return light;
  }
}

class MeadowPlantRim {
  const MeadowPlantRim._({
    required this.spots,
    required this.lifts,
    required this.corners,
    required this.indices,
    required this.tuck,
    required this.texture,
  });

  static MeadowPlantRim? of(
    MeadowPlant plant,
    MeadowPlantSprite sprite,
    double density,
  ) {
    final MeadowSnowRim rim = MeadowSnowRim.over(
      meadowPlantEdges(plant.art),
      depth: meadowBloomSnowDepth,
    );
    final Offset? inside = rim.inside;
    if (rim.isEmpty || inside == null) {
      return null;
    }
    final double scale = plant.scale * density;
    final Offset solid = sprite.source.topLeft + sprite.anchor + inside * scale;
    final Float32List spots = Float32List(rim.corners);
    final Uint8List corners = Uint8List(rim.corners ~/ 2);
    for (int i = 0; i < corners.length; i++) {
      final double x = sprite.anchor.dx + rim.places[i * 4 + 2] * scale;
      final double y = sprite.anchor.dy + rim.places[i * 4 + 3] * scale;
      spots
        ..[i * 2] = x
        ..[i * 2 + 1] = y;
      corners[i] =
          _nearest(y / sprite.source.height) * (_cells + 1) +
          _nearest(x / sprite.source.width);
    }
    return MeadowPlantRim._(
      spots: spots,
      lifts: rim.lifts,
      corners: corners,
      indices: rim.indices,
      tuck: meadowSnowTuck * scale,
      texture: Float32List.fromList(<double>[
        for (int i = 0; i < rim.corners; i++) ...<double>[solid.dx, solid.dy],
      ]),
    );
  }

  final Float32List spots;
  final Float32List lifts;
  final Uint8List corners;
  final Uint16List indices;
  final double tuck;
  final Float32List texture;
}

class MeadowPlantRims {
  MeadowPlantRims(MeadowPlants plants, this._atlas)
    : _waiting = List<MeadowPlant>.unmodifiable(plants.plants);

  final MeadowPlantAtlas _atlas;
  final List<MeadowPlant> _waiting;
  final Map<int, MeadowPlantRim> _rims = <int, MeadowPlantRim>{};
  int _next = 0;

  bool get isBuilt => _next >= _waiting.length;

  MeadowPlantRim? operator [](int dayIndex) => _rims[dayIndex];

  void step() {
    final int end = math.min(_waiting.length, _next + _rimsPerStep);
    for (final MeadowPlant plant in _waiting.getRange(_next, end)) {
      final MeadowPlantSprite? sprite = _atlas.spriteOf(plant.dayIndex);
      final MeadowPlantRim? rim = sprite == null
          ? null
          : MeadowPlantRim.of(plant, sprite, _atlas.density);
      if (rim != null) {
        _rims[plant.dayIndex] = rim;
      }
    }
    _next = end;
  }
}

int _nearest(double share) => (share * _cells).round().clamp(0, _cells);

class MeadowPlantMesh {
  Float32List _places = Float32List(_firstCorners * 2);
  Float32List _texture = Float32List(_firstCorners * 2);
  Int32List _colours = Int32List(_firstCorners);
  Uint16List _indices = Uint16List(_firstCorners * 3);
  int _cornerCount = 0;
  int _indexCount = 0;

  void draw(
    Canvas canvas,
    List<MeadowPlantPose> shown, {
    required int first,
    required int end,
    required Paint paint,
  }) {
    for (int i = first; i < end; i++) {
      final MeadowPlantPose pose = shown[i];
      final MeadowPlantRim? rim = pose.snow > 0 ? pose.look.rim : null;
      final int corners = _corners + (rim?.lifts.length ?? 0);
      if (_cornerCount + corners > _mostCorners) {
        _flush(canvas, paint);
      }
      _reserve(corners, _grid.length + (rim?.indices.length ?? 0));
      if (rim != null) {
        _addSnow(pose, rim, pose.look.snowIn(pose.light));
      }
      _addPlant(pose, pose.look.coloursIn(pose.light));
    }
    _flush(canvas, paint);
  }

  void _addPlant(MeadowPlantPose pose, Int32List colours) {
    final MeadowLitPlant look = pose.look;
    final Float32List spots = look._spots;
    _texture.setAll(_cornerCount * 2, look.texture);
    _colours.setAll(_cornerCount, colours);
    for (int i = 0; i < _corners; i++) {
      _place(_cornerCount + i, pose.placement, spots[i * 2], spots[i * 2 + 1]);
    }
    _addIndices(_grid);
    _cornerCount += _corners;
  }

  void _addSnow(MeadowPlantPose pose, MeadowPlantRim rim, Int32List colours) {
    final int corners = rim.lifts.length;
    final RSTransform placement = pose.placement;
    final double cos = placement.scos;
    final double sin = placement.ssin;
    final double tuck = rim.tuck * cos;
    final double snow = pose.snow;
    final Float32List spots = rim.spots;
    final Float32List lifts = rim.lifts;
    final Uint8List nearest = rim.corners;
    final Float32List places = _places;
    final Int32List written = _colours;
    for (int i = 0; i < corners; i += 2) {
      final int at = _cornerCount + i;
      final double x = spots[i];
      final double y = spots[i + 1];
      final double left = cos * x - sin * y + placement.tx;
      final double top = sin * x + cos * y + placement.ty;
      final int colour = colours[nearest[i >> 1]];
      places
        ..[at * 2] = left
        ..[at * 2 + 1] = top + tuck
        ..[at * 2 + 2] = left
        ..[at * 2 + 3] = top - lifts[i + 1] * snow;
      written
        ..[at] = colour
        ..[at + 1] = colour;
    }
    _texture.setAll(_cornerCount * 2, rim.texture);
    _addIndices(rim.indices);
    _cornerCount += corners;
  }

  void _place(int at, RSTransform placement, double x, double y) {
    _places
      ..[at * 2] = placement.scos * x - placement.ssin * y + placement.tx
      ..[at * 2 + 1] = placement.ssin * x + placement.scos * y + placement.ty;
  }

  void _addIndices(Uint16List indices) {
    final Uint16List written = _indices;
    final int from = _indexCount;
    final int corner = _cornerCount;
    for (int i = 0; i < indices.length; i++) {
      written[from + i] = corner + indices[i];
    }
    _indexCount += indices.length;
  }

  void _flush(Canvas canvas, Paint paint) {
    if (_indexCount == 0) {
      return;
    }
    final Vertices mesh = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_places, 0, _cornerCount * 2),
      textureCoordinates: Float32List.sublistView(
        _texture,
        0,
        _cornerCount * 2,
      ),
      colors: Int32List.sublistView(_colours, 0, _cornerCount),
      indices: Uint16List.sublistView(_indices, 0, _indexCount),
    );
    _cornerCount = 0;
    _indexCount = 0;
    try {
      canvas.drawVertices(mesh, meadowTintMode, paint);
    } finally {
      mesh.dispose();
    }
  }

  void _reserve(int corners, int indices) {
    final int cornerNeed = _cornerCount + corners;
    if (cornerNeed > _colours.length) {
      final int room = math.max(cornerNeed, _colours.length * 2);
      _places = Float32List(room * 2)..setRange(0, _cornerCount * 2, _places);
      _texture = Float32List(room * 2)..setRange(0, _cornerCount * 2, _texture);
      _colours = Int32List(room)..setRange(0, _cornerCount, _colours);
    }
    final int indexNeed = _indexCount + indices;
    if (indexNeed > _indices.length) {
      _indices = Uint16List(math.max(indexNeed, _indices.length * 2))
        ..setRange(0, _indexCount, _indices);
    }
  }
}
