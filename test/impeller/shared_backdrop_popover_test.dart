import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../features/garden/support/meadow_pixels.dart';

const Size _view = Size(800, 600);
const List<double> _ratios = <double>[1, 2];
const double _edge = 20;
const double _belowHeading = 8;
const int _medianLimit = 1;
const int _tailLimit = 6;
const GlobalObjectKey<State<StatefulWidget>> _shotKey =
    GlobalObjectKey<State<StatefulWidget>>('shared-popover-shot');

const Color _vividLayer = Color.fromRGBO(70, 130, 90, 0.6);
const Rect _vividPane = Rect.fromLTWH(100, 150, 400, 160);

void _ignoreDismiss() {}

const Widget _popover = MeadowGlassPopover(
  bottom: 140,
  onDismiss: _ignoreDismiss,
  heading: meadowSeasonHeading,
  children: <Widget>[SizedBox(height: 220)],
);

Widget _paneOverVividLayer(SharedBackdropLook look) => Stack(
  fit: StackFit.expand,
  children: <Widget>[
    const ColoredBox(color: _vividLayer),
    Positioned.fromRect(
      rect: _vividPane,
      child: SharedBackdropPane(
        look: look,
        layerBelow: _vividLayer,
        child: const SizedBox.expand(),
      ),
    ),
  ],
);

Widget _scene(ui.Image picture, Widget front, {required bool shared}) {
  final Widget raw = RawImage(image: picture, fit: BoxFit.cover);
  final Widget stack = Stack(
    fit: StackFit.expand,
    children: <Widget>[
      if (shared) SharedBackdropSource(child: raw) else raw,
      front,
    ],
  );
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    builder: (BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child!,
    ),
    home: RepaintBoundary(
      key: _shotKey,
      child: shared ? SharedBackdrop(child: stack) : stack,
    ),
  );
}

Future<ui.Image> _referencePicture(WidgetTester tester) async {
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
  return picture;
}

Future<Uint8List> _shot(WidgetTester tester, Rect area, double ratio) async {
  final RenderRepaintBoundary boundary = tester
      .renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
  final Uint8List rgba = (await tester.runAsync(() async {
    final ui.Image image = await boundary.toImage(pixelRatio: ratio);
    try {
      return await rgbaOf(image);
    } finally {
      image.dispose();
    }
  }))!;
  final int width = (_view.width * ratio).round();
  final int left = (area.left * ratio).ceil();
  final int right = (area.right * ratio).floor();
  final BytesBuilder inside = BytesBuilder(copy: false);
  for (
    int y = (area.top * ratio).ceil();
    y < (area.bottom * ratio).floor();
    y++
  ) {
    inside.add(rgba.sublist((y * width + left) * 4, (y * width + right) * 4));
  }
  return inside.takeBytes();
}

Future<void> _expectSharedMatchesOwn(
  WidgetTester tester, {
  required String name,
  required ui.Image picture,
  required Widget front,
  required Rect Function() measured,
}) async {
  addTearDown(tester.view.reset);
  for (final double ratio in _ratios) {
    final String shown = '$name at ${ratio}x';
    tester.view.physicalSize = _view * ratio;
    tester.view.devicePixelRatio = ratio;

    await tester.pumpWidget(_scene(picture, front, shared: false));
    await tester.pump();
    final Rect area = measured();
    expect(area.width > 100 && area.height > 100, isTrue, reason: '$area');
    final Uint8List own = await _shot(tester, area, ratio);
    await tester.pumpWidget(const SizedBox());

    await tester.pumpWidget(_scene(picture, front, shared: true));
    final SharedBackdropState scope = tester.state<SharedBackdropState>(
      find.byType(SharedBackdrop),
    );
    for (int i = 0; i < 4 && scope.debugCopies < 1; i++) {
      await tester.pump();
    }
    await tester.pump();
    await tester.pump();
    expect(scope.debugCopies, greaterThanOrEqualTo(1), reason: shown);
    expect(
      tester.layers.whereType<BackdropFilterLayer>(),
      isEmpty,
      reason: '$shown still blurs its own backdrop',
    );
    expect(measured(), area, reason: shown);
    final List<int> differences = sortedPixelDifferences(
      own,
      await _shot(tester, area, ratio),
    );
    final int median = percentileOf(differences, 0.5);
    final int tail = percentileOf(differences, 0.995);
    expect(
      median <= _medianLimit && tail <= _tailLimit,
      isTrue,
      reason: '$shown: median $median, p99.5 $tail',
    );
    await tester.pumpWidget(const SizedBox());
  }
}

Rect _popoverBelowHeading(WidgetTester tester) {
  final Rect inner = tester
      .getRect(find.byKey(meadowPopoverKey))
      .deflate(_edge);
  final double heading = tester.getRect(find.text(meadowSeasonHeading)).bottom;
  return Rect.fromLTRB(
    inner.left,
    heading + _belowHeading,
    inner.right,
    inner.bottom,
  );
}

void main() {
  testWidgets(
    'a meadow popover painted from the shared copy is as dim as one blurring '
    'the dimmed meadow behind it',
    (WidgetTester tester) async {
      await _expectSharedMatchesOwn(
        tester,
        name: 'the meadow popover',
        picture: await _referencePicture(tester),
        front: _popover,
        measured: () => _popoverBelowHeading(tester),
      );
    },
  );

  testWidgets(
    'a coloured layer below a shared pane shows with the saturation of the '
    'pane, whichever order it blurs and saturates in',
    (WidgetTester tester) async {
      final ui.Image picture = await _referencePicture(tester);
      for (final bool saturatesFirst in <bool>[true, false]) {
        await _expectSharedMatchesOwn(
          tester,
          name: 'a pane that saturates ${saturatesFirst ? 'first' : 'last'}',
          picture: picture,
          front: _paneOverVividLayer(
            SharedBackdropLook(
              sigma: meadowPopoverBlur,
              saturation: glassSaturation,
              saturatesFirst: saturatesFirst,
            ),
          ),
          measured: () => _vividPane.deflate(_edge),
        );
      }
    },
  );
}
