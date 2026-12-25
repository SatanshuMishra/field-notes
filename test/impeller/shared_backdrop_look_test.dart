import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/glass/glass.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/garden/support/meadow_pixels.dart';

const Size _view = Size(800, 600);
const double _ratio = 2;
const Rect _first = Rect.fromLTWH(100, 100, 300, 200);
const Rect _second = Rect.fromLTWH(150, 480, 500, 80);
const double _inset = 2;
const GlobalObjectKey<State<StatefulWidget>> _shotKey =
    GlobalObjectKey<State<StatefulWidget>>('shared-backdrop-shot');

Widget _panel(Rect at) => Positioned(
  left: at.left,
  top: at.top,
  child: GlassSurface(
    tone: GlassTone.scene,
    borderRadius: const BorderRadius.all(Radius.circular(18)),
    child: SizedBox(width: at.width, height: at.height),
  ),
);

Widget _scene(ui.Image picture, {required bool shared}) {
  final Widget raw = RawImage(image: picture, fit: BoxFit.cover);
  final Widget stack = Stack(
    children: <Widget>[
      Positioned.fill(child: shared ? SharedBackdropSource(child: raw) : raw),
      _panel(_first),
      _panel(_second),
    ],
  );
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    home: RepaintBoundary(
      key: _shotKey,
      child: shared ? SharedBackdrop(child: stack) : stack,
    ),
  );
}

Future<Uint8List> _shot(WidgetTester tester) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  return (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: _ratio);
    try {
      return await rgbaOf(image);
    } finally {
      image.dispose();
    }
  }))!;
}

Uint8List _region(Uint8List rgba, Rect logical) {
  final int width = (_view.width * _ratio).round();
  final Rect area = logical.deflate(_inset);
  final int left = (area.left * _ratio).ceil();
  final int top = (area.top * _ratio).ceil();
  final int right = (area.right * _ratio).floor();
  final int bottom = (area.bottom * _ratio).floor();
  final BytesBuilder out = BytesBuilder(copy: false);
  for (int y = top; y < bottom; y++) {
    out.add(rgba.sublist((y * width + left) * 4, (y * width + right) * 4));
  }
  return out.takeBytes();
}

bool _outsidePanels(int index) {
  final int width = (_view.width * _ratio).round();
  final Offset at = Offset(
    (index % width + 0.5) / _ratio,
    (index ~/ width + 0.5) / _ratio,
  );
  return !_first.contains(at) && !_second.contains(at);
}

bool _holdsBackdropFilter(WidgetTester tester) =>
    tester.layers.any((Layer layer) => layer is BackdropFilterLayer);

void main() {
  testWidgets(
    'glass painted from the shared copy matches glass that blurs its own backdrop',
    (WidgetTester tester) async {
      tester.view.physicalSize = _view * _ratio;
      tester.view.devicePixelRatio = _ratio;
      addTearDown(tester.view.reset);
      final ui.Image picture = (await tester.runAsync(() async {
        final ui.Codec codec = await ui.instantiateImageCodec(
          File('test/impeller/references/meadow_noon_desktop_1080.png')
              .readAsBytesSync(),
        );
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      }))!;
      addTearDown(picture.dispose);

      await tester.pumpWidget(_scene(picture, shared: false));
      await tester.pump();
      expect(_holdsBackdropFilter(tester), isTrue);
      final Uint8List own = await _shot(tester);

      await tester.pumpWidget(_scene(picture, shared: true));
      final SharedBackdropState scope = tester.state<SharedBackdropState>(
        find.byType(SharedBackdrop),
      );
      for (int i = 0; i < 10 && scope.debugCopies < 1; i++) {
        await tester.pump();
      }
      await tester.pump();
      expect(scope.debugCopies, greaterThanOrEqualTo(1));
      expect(_holdsBackdropFilter(tester), isFalse);
      final Uint8List copied = await _shot(tester);

      expect(copied.length, own.length);
      for (final Rect panel in <Rect>[_first, _second]) {
        final List<int> differences = sortedPixelDifferences(
          _region(own, panel),
          _region(copied, panel),
        );
        expect(percentileOf(differences, 0.5), lessThanOrEqualTo(1));
        expect(percentileOf(differences, 0.995), lessThanOrEqualTo(6));
      }
      int outsideDifferent = 0;
      for (int i = 0; i < own.length; i += 4) {
        if (!_outsidePanels(i ~/ 4)) {
          continue;
        }
        if (own[i] != copied[i] ||
            own[i + 1] != copied[i + 1] ||
            own[i + 2] != copied[i + 2] ||
            own[i + 3] != copied[i + 3]) {
          outsideDifferent++;
        }
      }
      expect(outsideDifferent, 0);
    },
  );
}
