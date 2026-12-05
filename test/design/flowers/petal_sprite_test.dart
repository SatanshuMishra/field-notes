import 'dart:ui' as ui;

import 'package:field_notes/design/flowers/petal_art.dart';
import 'package:field_notes/design/flowers/petal_sprite.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

PetalArt get _peony => petalArtFor(FlowerKind.peony)!;

Size get _wide => _peony.sizeOn(PetalScreen.wide);

void main() {
  test('a petal sprite is drawn at four times the screen density', () {
    final ui.Image sprite = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 2,
      alternate: false,
    );

    expect(sprite.width, (_wide.width * 2 * 4).ceil());
    expect(sprite.height, (_wide.height * 2 * 4).ceil());
  });

  test('a petal sprite is made once and reused', () {
    final ui.Image first = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 2,
      alternate: false,
    );
    final ui.Image again = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 2,
      alternate: false,
    );
    final ui.Image alternate = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 2,
      alternate: true,
    );

    expect(identical(first, again), isTrue);
    expect(identical(first, alternate), isFalse);
  });

  test('sprites for an old pixel ratio are released', () {
    final ui.Image old = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 2,
      alternate: false,
    );
    final ui.Image current = petalSprite(
      _peony,
      size: _wide,
      pixelRatio: 3,
      alternate: false,
    );

    expect(old.debugDisposed, isTrue);
    expect(current.debugDisposed, isFalse);
  });
}
