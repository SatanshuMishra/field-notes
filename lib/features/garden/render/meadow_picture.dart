import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/features/garden/engine/meadow_engine.dart';
import 'package:field_notes/features/garden/engine/meadow_frame.dart';
import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_grass.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_plants.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart'
    hide MeadowRange;
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';

const int meadowPictureWidth = 4200;
const int meadowPictureHeight = 1920;
const double meadowPictureDensity = meadowPictureWidth / meadowWorldWidth;

const ui.Size _pictureSize = ui.Size(
  meadowWorldWidth * meadowPictureDensity,
  meadowWorldHeight * meadowPictureDensity,
);
const int _snapshotsPerFrame = 4;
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
    SeasonMoment? season,
    bool handDrawn = true,
  }) {
    final Future<Uint8List> picture = _rendering.then(
      (void _) => meadowPicture(
        year: year,
        seed: seed,
        sky: sky,
        morning: morning,
        growthPoint: growthPoint,
        season: season,
        handDrawn: handDrawn,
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
  SeasonMoment? season,
  bool handDrawn = true,
}) => _render(
  year: year,
  seed: seed,
  sky: sky,
  morning: morning,
  growthPoint: growthPoint ?? year.limit,
  season: season ?? const SeasonMoment.settled(Season.summer),
  handDrawn: handDrawn,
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
  required SeasonMoment season,
  required bool handDrawn,
}) async {
  final _Land land = await Isolate.run<_Land>(() => _landOf(seed, year));
  final MeadowEngine engine = MeadowEngine(
    terrain: land.terrain,
    plants: land.plants,
    grass: land.grass,
    density: meadowPictureDensity,
    programs: await MeadowPrograms.load(),
    handDrawn: handDrawn,
  );
  try {
    await _stepPaced(engine.step);
    return await _encode(
      engine,
      MeadowFrame(
        palette: MeadowPalette.from(
          sky: sky,
          morning: morning,
          heavyShare: year.heavyShare,
        ),
        viewport: _wholeLand,
        time: 0,
        animate: false,
        growthPoint: growthPoint,
        mode: MeadowSceneMode.full,
        heaviest: year.heaviest,
        season: season,
      ),
    );
  } finally {
    engine.dispose();
  }
}

Future<Uint8List> _encode(MeadowEngine engine, MeadowFrame frame) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  engine.paint(ui.Canvas(recorder), _pictureSize, frame);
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
