import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_atlas.dart';
import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_item_lights.dart';
import 'package:field_notes/features/garden/engine/meadow_kept_background.dart';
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

  void draw(
    Canvas canvas,
    MeadowFrame frame,
    MeadowLight Function(MeadowFrame frame) lightOf,
    Rect visible,
    MeadowScreen? screen,
  );

  void release(MeadowScreen screen);

  void dispose();
}

const int _everyPlantByte = 9007199254740991;
const int _unseenAfter = 12;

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

  void paint(
    Canvas canvas,
    Size size,
    MeadowFrame given, {
    MeadowScreen? screen,
  }) {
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
    (_layer ??= _CanvasLayer(
      terrain: _terrain,
      plants: _plants,
      masks: _masks,
      atlas: _atlas,
      rims: _rims,
      creatures: creatures,
      programs: programs,
    )).draw(canvas, frame, _lightOf, visible, screen);
    canvas.restore();
  }

  void release(MeadowScreen screen) => _layer?.release(screen);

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

  MeadowLight _lightOf(MeadowFrame frame) => MeadowLight(
    palette: frame.palette,
    now: frame.now,
    landTop: _masks.mountainRect.top,
    land: _landAt,
  );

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
         clouds: programs.clouds,
         terrain: terrain,
       ),
       _rays = programs.rays,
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
  final MeadowProgram _rays;
  final MeadowItemLights _lights = MeadowItemLights();
  final Map<MeadowScreen, MeadowKeptBackground> _kept =
      <MeadowScreen, MeadowKeptBackground>{};
  final Map<MeadowScreen, int> _drawnAt = <MeadowScreen, int>{};
  int _draws = 0;

  @override
  int get heldBytes => _kept.values.fold(
    _background.heldBytes,
    (int sum, MeadowKeptBackground kept) => sum + kept.heldBytes,
  );

  @override
  int get reflectionsMade => _background.reflectionsMade;

  @override
  void draw(
    Canvas canvas,
    MeadowFrame frame,
    MeadowLight Function(MeadowFrame frame) lightOf,
    Rect visible,
    MeadowScreen? screen,
  ) {
    final List<double> transform = canvas.getTransform();
    final double pixel =
        1 /
        math.sqrt(transform[0] * transform[0] + transform[1] * transform[1]);
    final MeadowPlacement? placement = frame.animate ? screen?.placement : null;
    _forgetUnseen(screen);
    final MeadowKeptBackground? kept = _keptFor(screen, placement);
    _sprites.beginFrame(visible);
    final MeadowLook look =
        (placement == null
            ? null
            : kept?.paint(
                canvas,
                frame: frame,
                lightOf: lightOf,
                placement: placement,
                pixel: pixel,
                visible: visible,
                falls: (MeadowLook look) =>
                    _sprites.paintFalls(canvas, look.frame, look.light, pixel),
                feet: _sprites.fallFeet,
              )) ??
        _paintWhole(
          canvas,
          (frame: frame, light: lightOf(frame)),
          pixel,
          visible,
        );
    final MeadowFrame shown = look.frame;
    final MeadowLight light = look.light;
    final MeadowItemLights lights = (kept?.lights ?? _lights)
      ..take((
        palette: shown.palette,
        light: light,
        turn: MeadowSeasonTurn(shown.season),
      ), eased: placement?.rolls ?? false);
    _sprites
      ..paintWaterMarks(canvas, shown, light)
      ..paintMist(canvas, shown, light)
      ..paintItems(canvas, shown, light, lights)
      ..paintFalling(canvas, shown, light)
      ..paintFlyers(canvas, shown, light)
      ..paintFireflies(canvas, shown, light)
      ..paintSpot(canvas, shown, light)
      ..paintCaption(canvas, shown);
  }

  void _forgetUnseen(MeadowScreen? screen) {
    _draws++;
    if (screen != null) {
      _drawnAt[screen] = _draws;
    }
    _kept.forEach((MeadowScreen each, MeadowKeptBackground kept) {
      if (_draws - (_drawnAt[each] ?? 0) == _unseenAfter) {
        kept.forget();
      }
    });
  }

  MeadowKeptBackground? _keptFor(
    MeadowScreen? screen,
    MeadowPlacement? placement,
  ) {
    if (screen == null) {
      return null;
    }
    if (placement == null) {
      return _kept[screen]?..forget();
    }
    return _kept.putIfAbsent(
      screen,
      () => MeadowKeptBackground(
        background: _background,
        masks: _masks,
        rays: _rays,
      ),
    );
  }

  MeadowLook _paintWhole(
    Canvas canvas,
    MeadowLook look,
    double pixel,
    Rect visible,
  ) {
    _background
      ..prepare(
        masks: _masks,
        frame: look.frame,
        light: look.light,
        pixel: pixel,
        visible: visible,
      )
      ..drawPart(canvas, MeadowBackgroundPart.sky, _masks, visible);
    _sprites.paintFalls(canvas, look.frame, look.light, pixel);
    _background.drawPart(canvas, MeadowBackgroundPart.land, _masks, visible);
    return look;
  }

  @override
  void release(MeadowScreen screen) {
    _drawnAt.remove(screen);
    _kept.remove(screen)?.dispose();
  }

  @override
  void dispose() {
    for (final MeadowKeptBackground kept in _kept.values) {
      kept.dispose();
    }
    _kept.clear();
    _background.dispose();
    _sprites.dispose();
  }
}
