import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/onboarding/chapters/year_chapter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/garden/support/meadow_pixels.dart';

const Size _view = Size(800, 600);
const List<double> _ratios = <double>[1, 2];
const Rect _pane = Rect.fromLTWH(100, 150, 400, 160);
const double _edge = 20;
const int _medianLimit = 1;
const int _tailLimit = 6;
const Color _darkFill = Color.fromRGBO(28, 22, 16, 0.5);
const BorderRadius _radius = BorderRadius.all(Radius.circular(18));
const GlobalObjectKey<State<StatefulWidget>> _shotKey =
    GlobalObjectKey<State<StatefulWidget>>('shared-pane-shot');

Widget _filled(SharedBackdropLook look) => SharedBackdropPane(
  borderRadius: _radius,
  look: look,
  child: const ColoredBox(color: _darkFill, child: SizedBox.expand()),
);

final Map<String, Widget Function()> _panes = <String, Widget Function()>{
  'the year screen box': () => _filled(yearBoxLook),
  'the year screen replay button': () => _filled(yearButtonLook),
  'the flower glass tip': () => _filled(meadowGlassTipLook),
  'the meadow popover glass': () => const MeadowGlass(
    borderRadius: _radius,
    shadows: <BoxShadow>[],
    child: SizedBox.expand(),
  ),
  'the glass surface': () => const GlassSurface(
    tone: GlassTone.scene,
    borderRadius: _radius,
    child: SizedBox.expand(),
  ),
};

Widget _scene(ui.Image picture, Widget pane, {required bool shared}) {
  final Widget raw = RawImage(image: picture, fit: BoxFit.cover);
  final Widget stack = Stack(
    children: <Widget>[
      Positioned.fill(child: shared ? SharedBackdropSource(child: raw) : raw),
      Positioned.fromRect(rect: _pane, child: pane),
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

Future<Uint8List> _shot(WidgetTester tester, double ratio) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  return (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: ratio);
    try {
      return await rgbaOf(image);
    } finally {
      image.dispose();
    }
  }))!;
}

Uint8List _inside(Uint8List rgba, double ratio) {
  final int width = (_view.width * ratio).round();
  final Rect area = _pane.deflate(_edge);
  final int left = (area.left * ratio).ceil();
  final int right = (area.right * ratio).floor();
  final BytesBuilder out = BytesBuilder(copy: false);
  for (
    int y = (area.top * ratio).ceil();
    y < (area.bottom * ratio).floor();
    y++
  ) {
    out.add(rgba.sublist((y * width + left) * 4, (y * width + right) * 4));
  }
  return out.takeBytes();
}

void main() {
  testWidgets(
    'every pane painted from the shared copy matches the pane blurring its own '
    'backdrop with its own filter',
    (WidgetTester tester) async {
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

      for (final double ratio in _ratios) {
        tester.view.physicalSize = _view * ratio;
        tester.view.devicePixelRatio = ratio;
        for (final MapEntry<String, Widget Function()> pane in _panes.entries) {
          final String name = '${pane.key} at ${ratio}x';
          await tester.pumpWidget(_scene(picture, pane.value(), shared: false));
          await tester.pump();
          final Uint8List own = await _shot(tester, ratio);
          await tester.pumpWidget(const SizedBox());

          await tester.pumpWidget(_scene(picture, pane.value(), shared: true));
          final SharedBackdropState scope = tester.state<SharedBackdropState>(
            find.byType(SharedBackdrop),
          );
          for (int i = 0; i < 4 && scope.debugCopies < 1; i++) {
            await tester.pump();
          }
          await tester.pump();
          await tester.pump();
          expect(scope.debugCopies, greaterThanOrEqualTo(1), reason: name);
          expect(
            tester.layers.whereType<BackdropFilterLayer>(),
            isEmpty,
            reason: '$name still blurs its own backdrop',
          );
          final List<int> differences = sortedPixelDifferences(
            _inside(own, ratio),
            _inside(await _shot(tester, ratio), ratio),
          );
          final int median = percentileOf(differences, 0.5);
          final int tail = percentileOf(differences, 0.995);
          expect(
            median <= _medianLimit && tail <= _tailLimit,
            isTrue,
            reason: '$name: median $median, p99.5 $tail',
          );
          await tester.pumpWidget(const SizedBox());
        }
      }
    },
  );
}
