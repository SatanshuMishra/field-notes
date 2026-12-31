import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_light.dart';
import 'package:field_notes/features/garden/engine/meadow_lit_piece.dart';
import 'package:field_notes/features/garden/engine/meadow_masks.dart';
import 'package:field_notes/features/garden/engine/meadow_season_art.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:flutter/widgets.dart' show Matrix4;
import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Rect _piece = Rect.fromLTWH(1040, 340, 240, 336);
const Rect _view = Rect.fromLTWH(1000, 300, 340, 440);
const int _angles = 40;
const double _furthestTurn = 0.03;

Image _solid() {
  final PictureRecorder recorder = PictureRecorder();
  Canvas(recorder).drawRect(
    Offset.zero & _piece.size,
    Paint()..color = const Color(0xFF406040),
  );
  final Picture picture = recorder.endRecording();
  final Image image = picture.toImageSync(
    _piece.width.round(),
    _piece.height.round(),
  );
  picture.dispose();
  return image;
}

void main() {
  test('a swaying spruce shows no gap between its lit cells', () async {
    final Image image = _solid();
    addTearDown(image.dispose);
    final MeadowLitPiece piece = MeadowLitPiece(
      MeadowMask(image: image, rect: _piece),
      order: 0.5,
      turns: true,
    );
    addTearDown(piece.dispose);
    final MeadowLight light = MeadowLight(
      palette: MeadowPalette.from(
        sky: meadowHour(18),
        morning: false,
        heavyShare: 0,
      ),
      now: 0,
      landTop: 0,
      land: (Offset at) => 1,
    );
    int seeThrough = 0;
    for (int step = 1; step <= _angles; step++) {
      final double angle = _furthestTurn * step / _angles;
      final Matrix4 turned = Matrix4.identity()
        ..translateByDouble(_piece.center.dx, _piece.bottom, 0, 1)
        ..rotateZ(angle)
        ..translateByDouble(-_piece.center.dx, -_piece.bottom, 0, 1);
      final PictureRecorder recorder = PictureRecorder();
      piece.draw(
        Canvas(recorder)..translate(-_view.left, -_view.top),
        light,
        shaderOf: (Image image) => ImageShader(
          image,
          TileMode.clamp,
          TileMode.clamp,
          Matrix4.identity().storage,
        ),
        shift: MeadowSeasonShift.saturation(0.5),
        matrix: Float64List.fromList(turned.storage),
      );
      final Picture picture = recorder.endRecording();
      final Image drawn = picture.toImageSync(
        _view.width.round(),
        _view.height.round(),
      );
      final Uint8List pixels = (await drawn.toByteData())!.buffer.asUint8List();
      drawn.dispose();
      picture.dispose();
      final Rect inside = _piece.shift(-_view.topLeft).deflate(16);
      for (int y = inside.top.round(); y < inside.bottom; y++) {
        for (int x = inside.left.round(); x < inside.right; x++) {
          if (pixels[(y * _view.width.round() + x) * 4 + 3] < 255) {
            seeThrough++;
          }
        }
      }
    }
    expect(seeThrough, 0);
  }, timeout: Timeout.none);
}
