import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'package:field_notes/design/flowers/petal_art.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';

const double _oversample = 4;

typedef _SpriteKey = ({FlowerKind kind, Size size, bool alternate});

final class _SpriteShelf {
  double? pixelRatio;
  final Map<_SpriteKey, ui.Image> images = <_SpriteKey, ui.Image>{};

  void moveTo(double ratio) {
    if (pixelRatio == ratio) {
      return;
    }
    for (final ui.Image image in images.values) {
      image.dispose();
    }
    images.clear();
    pixelRatio = ratio;
  }
}

final _SpriteShelf _shelf = _SpriteShelf();

ui.Image petalSprite(
  PetalArt art, {
  required Size size,
  required double pixelRatio,
  required bool alternate,
}) {
  if (!pixelRatio.isFinite || pixelRatio <= 0) {
    throw ArgumentError.value(pixelRatio, 'pixelRatio', 'must be positive');
  }
  if (size.isEmpty || !size.isFinite) {
    throw ArgumentError.value(size, 'size', 'must be finite and not empty');
  }
  _shelf.moveTo(pixelRatio);
  return _shelf.images.putIfAbsent((
    kind: art.kind,
    size: size,
    alternate: alternate,
  ), () => _drawn(art, size, pixelRatio, alternate));
}

ui.Image _drawn(PetalArt art, Size size, double pixelRatio, bool alternate) {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder)
    ..scale(pixelRatio * _oversample)
    ..translate(size.width / 2, size.height / 2);
  art.paint(canvas, size: size, alternate: alternate);
  final ui.Picture picture = recorder.endRecording();
  try {
    return picture.toImageSync(
      (size.width * pixelRatio * _oversample).ceil(),
      (size.height * pixelRatio * _oversample).ceil(),
    );
  } finally {
    picture.dispose();
  }
}
