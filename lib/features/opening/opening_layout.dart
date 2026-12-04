import 'package:flutter/widgets.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/flowers/petal_art.dart';

const double _phonePlantShare = 0.29;
const double _desktopPlantShare = 0.40;
const double _phoneCentreShare = 0.46;
const double _plantViewHeight = 190;
const double _drawingMiddle = 122;
const double _plantMiddleX = 50;

@immutable
class OpeningLayout {
  const OpeningLayout({
    required this.size,
    required this.scale,
    required this.origin,
    required this.screen,
  });

  factory OpeningLayout.of(Size size, ShellLayout shell, double topInset) {
    final double height = size.height;
    final (double scale, double centreY) = switch (shell) {
      ShellLayout.bottomBar => (
        _phonePlantShare * height / _plantViewHeight,
        topInset + (height - topInset) * _phoneCentreShare,
      ),
      ShellLayout.sidebar => (
        _desktopPlantShare * height / _plantViewHeight,
        height / 2,
      ),
    };
    return OpeningLayout(
      size: size,
      scale: scale,
      origin: Offset(
        size.width / 2 - _plantMiddleX * scale,
        centreY - _drawingMiddle * scale,
      ),
      screen: switch (shell) {
        ShellLayout.bottomBar => PetalScreen.narrow,
        ShellLayout.sidebar => PetalScreen.wide,
      },
    );
  }

  final Size size;
  final double scale;
  final Offset origin;
  final PetalScreen screen;

  Offset toScreen(Offset plant) => origin + plant * scale;

  @override
  bool operator ==(Object other) =>
      other is OpeningLayout &&
      other.size == size &&
      other.scale == scale &&
      other.origin == origin &&
      other.screen == screen;

  @override
  int get hashCode => Object.hash(size, scale, origin, screen);
}
