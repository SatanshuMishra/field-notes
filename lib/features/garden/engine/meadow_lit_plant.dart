import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_piece.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_vertex_batch.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:flutter/foundation.dart';

const int meadowFleckSegments = 8;
const int _cells = 2;
const int _corners = (_cells + 1) * (_cells + 1);
const int _cornerIndices = _cells * _cells * 6;
const double _capWidth = 5.2;
const double _capHeight = 2.3;
const double _capLift = 2.6;
const double _capAlpha = 0.95;
const int _rgbMask = 0x00ffffff;

@immutable
class MeadowPlantPose {
  const MeadowPlantPose({
    required this.look,
    required this.placement,
    required this.grown,
    required this.opacity,
  });

  final MeadowLitPlant look;
  final RSTransform placement;
  final double grown;
  final double opacity;
}

class MeadowLitPlant {
  MeadowLitPlant(
    this.plant,
    this.sprite, {
    required this._rest,
    required this.order,
  });

  final MeadowPlant plant;
  final MeadowPlantSprite sprite;
  final double order;
  final RSTransform _rest;
  MeadowLight? _light;
  Int32List _colours = Int32List(_corners);
  Int32List _capColours = Int32List(0);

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
  late final Float64List _heads = Float64List.fromList(<double>[
    for (final Offset head in plant.heads) ...<double>[
      (head.dx - _rest.tx) / _rest.scos,
      (head.dy - _rest.ty) / _rest.scos,
    ],
  ]);
  late final Rect _area = Rect.fromLTWH(
    _rest.tx,
    _rest.ty,
    sprite.source.width * _rest.scos,
    sprite.source.height * _rest.scos,
  );

  Int32List coloursIn(MeadowLight light) {
    _light = _litBy(light);
    return _colours;
  }

  void writePlaces(Float32List places, int at, RSTransform placement) {
    for (int i = 0; i < _spots.length; i += 2) {
      final double x = _spots[i];
      final double y = _spots[i + 1];
      places
        ..[at + i] = placement.scos * x - placement.ssin * y + placement.tx
        ..[at + i + 1] = placement.ssin * x + placement.scos * y + placement.ty;
    }
  }

  void snowOn(
    MeadowVertexBatch batch,
    MeadowPlantPose pose, {
    required MeadowLight light,
    required double snow,
    required double feather,
  }) {
    _light = _litBy(light);
    final RSTransform placement = pose.placement;
    final double size = plant.scale * pose.grown;
    final int alpha = (_capAlpha * snow * pose.opacity * 255).round() << 24;
    final Size radii = Size(_capWidth * size, _capHeight * size);
    for (int i = 0; i < _capColours.length; i++) {
      final double x = _heads[i * 2];
      final double y = _heads[i * 2 + 1];
      batch.fleck(
        centre: Offset(
          placement.scos * x - placement.ssin * y + placement.tx,
          placement.ssin * x +
              placement.scos * y +
              placement.ty -
              _capLift * size,
        ),
        radii: radii,
        angle: 0,
        feather: feather,
        argb: alpha | _capColours[i],
        segments: meadowFleckSegments,
      );
    }
  }

  MeadowLight _litBy(MeadowLight light) {
    final MeadowLight? held = _light;
    if (held != null && held.shadesLike(light, _area)) {
      return held;
    }
    _colours = Int32List.fromList(<int>[
      for (int i = 0; i < _spots.length; i += 2)
        light
            .at(
              Offset(
                _rest.tx + _rest.scos * _spots[i],
                _rest.ty + _rest.scos * _spots[i + 1],
              ),
            )
            .atop
            .toARGB32(),
    ]);
    _capColours = Int32List.fromList(<int>[
      for (final Offset head in plant.heads)
        light
                .at(head - Offset(0, _capLift * plant.scale))
                .onColour(meadowSnowLight)
                .toARGB32() &
            _rgbMask,
    ]);
    return light;
  }
}

class MeadowPlantMesh {
  Float32List _places = Float32List(0);
  Float32List _texture = Float32List(0);
  Int32List _colours = Int32List(0);
  Uint16List _indices = Uint16List(0);

  void draw(
    Canvas canvas,
    List<MeadowPlantPose> shown, {
    required int first,
    required int end,
    required MeadowLight light,
    required Paint paint,
  }) {
    final int count = end - first;
    _reserve(count);
    for (int i = 0; i < count; i++) {
      final MeadowPlantPose pose = shown[first + i];
      final int corner = i * _corners;
      pose.look.writePlaces(_places, corner * 2, pose.placement);
      _texture.setAll(corner * 2, pose.look.texture);
      _colours.setAll(corner, pose.look.coloursIn(light));
    }
    final Vertices mesh = Vertices.raw(
      VertexMode.triangles,
      Float32List.sublistView(_places, 0, count * _corners * 2),
      textureCoordinates: Float32List.sublistView(
        _texture,
        0,
        count * _corners * 2,
      ),
      colors: Int32List.sublistView(_colours, 0, count * _corners),
      indices: Uint16List.sublistView(_indices, 0, count * _cornerIndices),
    );
    try {
      canvas.drawVertices(mesh, meadowTintMode, paint);
    } finally {
      mesh.dispose();
    }
  }

  void _reserve(int count) {
    if (count * _corners <= _colours.length) {
      return;
    }
    final int room = math.max(count, _colours.length ~/ _corners * 2);
    _places = Float32List(room * _corners * 2);
    _texture = Float32List(room * _corners * 2);
    _colours = Int32List(room * _corners);
    _indices = meadowGridIndices(_cells, _cells, room);
  }
}
