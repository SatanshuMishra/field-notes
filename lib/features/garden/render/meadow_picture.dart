import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_creature_art.dart';
import 'package:field_notes/features/garden/render/meadow_layers.dart';
import 'package:field_notes/features/garden/render/meadow_night_overlay.dart';
import 'package:field_notes/features/garden/render/meadow_plant_atlas.dart';
import 'package:field_notes/features/garden/render/meadow_rays.dart';
import 'package:field_notes/features/garden/render/meadow_stage_painter.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';

const int meadowPictureWidth = 4200;
const int meadowPictureHeight = 1920;
const double meadowPictureDensity = meadowPictureWidth / meadowWorldWidth;

const ui.Size _pictureSize = ui.Size(
  meadowWorldWidth * meadowPictureDensity,
  meadowWorldHeight * meadowPictureDensity,
);
const int _snapshotsPerFrame = 4;
const int _everyPlantByte = 9007199254740991;
const MeadowViewport _wholeLand = MeadowViewport(
  scale: meadowPictureDensity,
  offset: ui.Offset.zero,
  pan: 0,
);

final class MeadowPictureException implements Exception {
  const MeadowPictureException(this.message);

  final String message;

  @override
  String toString() => 'MeadowPictureException: $message';
}

typedef _Land = ({
  MeadowTerrain terrain,
  MeadowPlants plants,
  List<MeadowGrassBand> grass,
});

final class MeadowPictureRenderer {
  Future<void> _rendering = Future<void>.value();

  Future<Uint8List> render({
    required MeadowYear year,
    required int seed,
    required SkyScene sky,
    required bool morning,
    int? growthPoint,
  }) {
    final Future<Uint8List> picture = _rendering.then(
      (void _) => meadowPicture(
        year: year,
        seed: seed,
        sky: sky,
        morning: morning,
        growthPoint: growthPoint,
      ),
    );
    _rendering = picture.then<void>((Uint8List _) {}, onError: (Object _) {});
    return picture;
  }
}

final Provider<MeadowPictureRenderer> meadowPictureRendererProvider =
    Provider<MeadowPictureRenderer>((Ref ref) => MeadowPictureRenderer());

Future<Uint8List> meadowPicture({
  required MeadowYear year,
  required int seed,
  required SkyScene sky,
  required bool morning,
  int? growthPoint,
}) => _render(
  year: year,
  seed: seed,
  sky: sky,
  morning: morning,
  growthPoint: growthPoint ?? year.limit,
);

_Land _landOf(int seed, MeadowYear year) {
  final MeadowTerrain terrain = buildMeadowTerrain(seed: seed, year: year);
  return (
    terrain: terrain,
    plants: buildMeadowPlants(seed: seed, year: year, terrain: terrain),
    grass: buildMeadowGrass(seed: seed, terrain: terrain),
  );
}

Future<void> _stepPaced(bool Function() step) async {
  bool more = true;
  while (more) {
    for (int taken = 0; more && taken < _snapshotsPerFrame; taken++) {
      more = step();
    }
    if (more) {
      await SchedulerBinding.instance.endOfFrame;
    }
  }
}

Future<Uint8List> _render({
  required MeadowYear year,
  required int seed,
  required SkyScene sky,
  required bool morning,
  required int growthPoint,
}) async {
  final _Land land = await Isolate.run<_Land>(() => _landOf(seed, year));
  final ui.FragmentProgram nightOverlay =
      meadowNightOverlayProgram ??
      await ui.FragmentProgram.fromAsset(meadowNightOverlayAsset);
  final MeadowPalette palette = MeadowPalette.from(
    sky: sky,
    morning: morning,
    heavyShare: year.heavyShare,
  );
  final MeadowLayers layers = MeadowLayers(
    terrain: land.terrain,
    grass: land.grass,
    density: meadowPictureDensity,
  )..recolour(palette);
  MeadowPlantAtlas? atlas;
  MeadowCreatureArt? creatures;
  MeadowRays? rays;
  try {
    await _stepPaced(layers.step);
    final MeadowPlantAtlas plantArt = atlas = MeadowPlantAtlas(
      land.plants,
      density: meadowPictureDensity,
      maxBytes: _everyPlantByte,
    );
    await _stepPaced(plantArt.step);
    final MeadowCreatureArt creatureArt = creatures = MeadowCreatureArt.build(
      density: meadowPictureDensity,
    );
    final MeadowRays sunRays = rays = MeadowRays(palette);
    await _stepPaced(sunRays.step);
    return await _encode(
      MeadowStagePainter(
        layers: layers,
        layersRevision: layers.revision,
        atlas: plantArt,
        creatures: creatureArt,
        rays: sunRays,
        raysRevision: sunRays.revision,
        terrain: land.terrain,
        plants: land.plants,
        palette: palette,
        viewport: _wholeLand,
        time: 0,
        animate: false,
        growthPoint: growthPoint,
        mode: MeadowSceneMode.full,
        heaviest: year.heaviest,
        nightOverlay: nightOverlay,
      ),
    );
  } finally {
    layers.dispose();
    atlas?.dispose();
    creatures?.dispose();
    rays?.dispose();
  }
}

Future<Uint8List> _encode(MeadowStagePainter painter) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  painter.paint(ui.Canvas(recorder), _pictureSize);
  final ui.Picture picture = recorder.endRecording();
  final ui.Image image;
  try {
    image = await picture.toImage(meadowPictureWidth, meadowPictureHeight);
  } finally {
    picture.dispose();
  }
  try {
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (png == null) {
      throw const MeadowPictureException(
        'The meadow picture could not be encoded as a PNG.',
      );
    }
    return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
  } finally {
    image.dispose();
  }
}
