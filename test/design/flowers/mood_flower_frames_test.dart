import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/flowers/flower_bloom.dart';
import 'package:field_notes/design/flowers/garden_plant_painter.dart';
import 'package:field_notes/design/flowers/garden_plant_spec.dart';
import 'package:field_notes/design/flowers/hand_drawn_bloom.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/mood/flower_kind.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const String _framesFolder = 'build/ship_1_14';
const double _pickerBloom = 88;
const double _todayBloom = 36;
const double _plantedHeight = 150;
const double _closeBloom = 140;
const double _gap = 16;

FieldNotesColors _colorsFor(Brightness brightness) => switch (brightness) {
  Brightness.light => FieldNotesColors.light,
  Brightness.dark => FieldNotesColors.dark,
};

Future<void> _render(
  WidgetTester tester, {
  required String name,
  required Size view,
  required Brightness brightness,
  required Color paper,
  required Widget child,
}) async {
  const double pixelRatio = 2;
  final GlobalKey boundary = GlobalKey();
  tester.view.physicalSize = view * pixelRatio;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: fieldNotesTheme(
        platform: TargetPlatform.windows,
        brightness: brightness,
      ),
      home: RepaintBoundary(
        key: boundary,
        child: ColoredBox(
          color: paper,
          child: Center(child: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final RenderRepaintBoundary render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final File target = File('$_framesFolder/$name.png');
  await tester.runAsync(() async {
    final ui.Image image = await render.toImage(pixelRatio: pixelRatio);
    try {
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (bytes == null) {
        throw StateError('Could not encode $name as PNG');
      }
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
  expect(target.existsSync(), isTrue, reason: name);
}

Widget _grid(List<Widget> cells, {required int columns}) => Column(
  mainAxisSize: MainAxisSize.min,
  children: <Widget>[
    for (int row = 0; row * columns < cells.length; row++)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: _gap / 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final Widget cell in cells.skip(row * columns).take(columns))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: _gap / 2),
                child: cell,
              ),
          ],
        ),
      ),
  ],
);

List<Widget> _blooms(double size) => <Widget>[
  for (final FlowerKind kind in handDrawnKindOrder)
    FlowerBloom(kind: kind, size: size),
];

class _PlantPainter extends CustomPainter {
  const _PlantPainter(this.spec);

  final GardenPlantSpec spec;

  @override
  void paint(Canvas canvas, Size size) =>
      GardenPlantPainter(spec).paint(canvas, size);

  @override
  bool shouldRepaint(_PlantPainter oldDelegate) => oldDelegate.spec != spec;
}

Widget _planted(FlowerKind kind) {
  final GardenPlantSpec spec = gardenPlantSpecFor(kind);
  return CustomPaint(
    size: Size(_plantedHeight / spec.ratio, _plantedHeight),
    painter: _PlantPainter(spec),
  );
}

void main() {
  testWidgets('renders the ten flowers as the picker shows them', (
    WidgetTester tester,
  ) async {
    await _render(
      tester,
      name: 'mood-picker',
      view: const Size(5 * (_pickerBloom + _gap) + 2 * _gap, 280),
      brightness: Brightness.light,
      paper: FieldNotesColors.light.paperShade,
      child: _grid(_blooms(_pickerBloom), columns: 5),
    );
    expect(find.byType(FlowerBloom), findsNWidgets(10));
  });

  testWidgets('renders the flowers on Today in light and dark', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in Brightness.values) {
      await _render(
        tester,
        name: 'mood-today-${brightness.name}',
        view: const Size(10 * (_todayBloom + _gap) + 2 * _gap, 96),
        brightness: brightness,
        paper: _colorsFor(brightness).page,
        child: _grid(_blooms(_todayBloom), columns: 10),
      );
      expect(find.byType(FlowerBloom), findsNWidgets(10));
    }
  });

  testWidgets('renders the planted flowers', (WidgetTester tester) async {
    await _render(
      tester,
      name: 'mood-planted',
      view: const Size(1100, 420),
      brightness: Brightness.light,
      paper: FieldNotesColors.light.paperShade,
      child: _grid(<Widget>[
        for (final FlowerKind kind in handDrawnKindOrder) _planted(kind),
      ], columns: 5),
    );
    expect(find.byType(CustomPaint), findsAtLeastNWidgets(10));
  });

  testWidgets('renders the flowers close up', (WidgetTester tester) async {
    await _render(
      tester,
      name: 'mood-close',
      view: const Size(5 * (_closeBloom + _gap) + 2 * _gap, 360),
      brightness: Brightness.light,
      paper: FieldNotesColors.light.paperShade,
      child: _grid(_blooms(_closeBloom), columns: 5),
    );
    expect(find.byType(FlowerBloom), findsNWidgets(10));
  });
}
