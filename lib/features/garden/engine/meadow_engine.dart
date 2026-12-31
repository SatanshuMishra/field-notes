import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_atlas.dart';
import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_plant.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/engine/meadow_sprites.dart';
import 'package:field_notes/features/garden/render/meadow_creature_art.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';

const Rect _world = Rect.fromLTWH(0, 0, meadowWorldWidth, meadowWorldHeight);

abstract interface class MeadowDrawingLayer {
  int get heldBytes;

  int get reflectionsMade;

  void draw(Canvas canvas, MeadowFrame frame, MeadowLight light, Rect visible);

  void dispose();
}

const int _everyPlantByte = 9007199254740991;

class MeadowEngine {
  MeadowEngine({
    required MeadowTerrain terrain,
    required MeadowPlants plants,
    required List<MeadowGrassBand> grass,
    required this.density,
    required this.programs,
    bool handDrawn = false,
  }) : _terrain = terrain,
       _plants = plants,
       _masks = MeadowMasks(
         terrain: terrain,
         grass: grass,
         density: density,
         handDrawn: handDrawn,
       ),
       _atlas = MeadowPlantAtlas(
         plants,
         density: density,
         maxBytes: _everyPlantByte,
       ) {
    _rims = MeadowPlantRims(plants, _atlas);
    _land = Path();
    for (final List<Offset> outline in terrain.sky.nightClip) {
      _land.addPolygon(outline, true);
    }
  }

  final double density;
  final MeadowTerrain _terrain;
  final MeadowPlants _plants;
  final MeadowPrograms programs;
  final MeadowMasks _masks;
  final MeadowPlantAtlas _atlas;
  late final MeadowPlantRims _rims;
  late final Path _land;
  MeadowCreatureArt? _creatures;
  MeadowDrawingLayer? _layer;
  int _atlasImages = 0;
  bool _disposed = false;

  bool get handDrawn => _masks.handDrawn;

  bool get ready =>
      !_disposed &&
      _masks.isBuilt &&
      _atlas.isReady &&
      _rims.isBuilt &&
      _creatures != null;

  int get heldBytes =>
      _masks.heldBytes +
      _atlas.imageBytes +
      (_creatures?.imageBytes ?? 0) +
      (_layer?.heldBytes ?? 0);

  int get imagesMade =>
      _masks.imagesMade + _atlasImages + (_creatures == null ? 0 : 1);

  int get reflectionsMade => _layer?.reflectionsMade ?? 0;

  bool step() {
    if (_disposed) {
      return false;
    }
    if (_creatures == null) {
      _creatures = MeadowCreatureArt.build(density: density);
    } else if (!_masks.isBuilt) {
      _masks.step();
    } else if (!_atlas.isReady) {
      _atlas.step();
      _atlasImages++;
    } else if (!_rims.isBuilt) {
      _rims.step();
    }
    return !ready;
  }

  void buildAll() {
    while (step()) {}
  }

  void paint(Canvas canvas, Size size, MeadowFrame given) {
    if (_disposed) {
      return;
    }
    final MeadowSeasonTurn season = MeadowSeasonTurn(given.season);
    final MeadowFrame frame = season.isPlain
        ? given
        : given.withPalette(season.palette(given.palette));
    final Rect visible = Rect.fromPoints(
      frame.viewport.toWorld(Offset.zero),
      frame.viewport.toWorld(size.bottomRight(Offset.zero)),
    ).intersect(_world);
    canvas
      ..save()
      ..translate(frame.viewport.offset.dx, frame.viewport.offset.dy)
      ..scale(frame.viewport.scale)
      ..clipRect(_world);
    final MeadowCreatureArt? creatures = _creatures;
    if (creatures == null || !_masks.isBuilt) {
      canvas.restore();
      return;
    }
    final MeadowLight light = MeadowLight(
      palette: frame.palette,
      now: frame.now,
      landTop: _masks.mountainRect.top,
      land: _landAt,
    );
    (_layer ??= _CanvasLayer(
      terrain: _terrain,
      plants: _plants,
      masks: _masks,
      atlas: _atlas,
      rims: _rims,
      creatures: creatures,
      programs: programs,
    )).draw(canvas, frame, light, visible);
    canvas.restore();
  }

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _layer?.dispose();
    _layer = null;
    _masks.dispose();
    _atlas.dispose();
    _creatures?.dispose();
    _creatures = null;
  }

  double _landAt(Offset point) {
    final Rect rect = _masks.mountainRect;
    if (!rect.contains(point)) {
      return 1;
    }
    return _land.contains(point) ? 1 : 0;
  }
}

class _CanvasLayer implements MeadowDrawingLayer {
  _CanvasLayer({
    required MeadowTerrain terrain,
    required MeadowPlants plants,
    required MeadowMasks masks,
    required MeadowPlantAtlas atlas,
    required MeadowPlantRims rims,
    required MeadowCreatureArt creatures,
    required MeadowPrograms programs,
  }) : _masks = masks,
       _background = MeadowBackground(
         sky: programs.sky,
         land: programs.land,
         reflection: programs.reflection,
         terrain: terrain,
       ),
       _sprites = MeadowSprites(
         terrain: terrain,
         plants: plants,
         masks: masks,
         atlas: atlas,
         rims: rims,
         creatures: creatures,
         order: MeadowItemOrder(masks, plants),
         falls: programs.falls,
         light: programs.light,
       );

  final MeadowMasks _masks;
  final MeadowBackground _background;
  final MeadowSprites _sprites;

  @override
  int get heldBytes => _background.heldBytes;

  @override
  int get reflectionsMade => _background.reflectionsMade;

  @override
  void draw(Canvas canvas, MeadowFrame frame, MeadowLight light, Rect visible) {
    final List<double> transform = canvas.getTransform();
    final double pixel =
        1 /
        math.sqrt(transform[0] * transform[0] + transform[1] * transform[1]);
    _sprites.beginFrame();
    _background.paint(
      canvas,
      part: MeadowBackgroundPart.sky,
      masks: _masks,
      frame: frame,
      light: light,
      pixel: pixel,
      visible: visible,
    );
    _sprites.paintFalls(canvas, frame, light, pixel);
    _background.paint(
      canvas,
      part: MeadowBackgroundPart.land,
      masks: _masks,
      frame: frame,
      light: light,
      pixel: pixel,
      visible: visible,
    );
    _sprites
      ..paintWaterMarks(canvas, frame, light)
      ..paintMist(canvas, frame, light)
      ..paintItems(canvas, frame, light)
      ..paintFalling(canvas, frame, light)
      ..paintFlyers(canvas, frame, light)
      ..paintFireflies(canvas, frame, light)
      ..paintSpot(canvas, frame, light)
      ..paintCaption(canvas, frame);
  }

  @override
  void dispose() {
    _background.dispose();
    _sprites.dispose();
  }
}
