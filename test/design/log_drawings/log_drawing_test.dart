import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/design/log_drawings/log_drawing.dart';
import 'package:field_notes/design/tokens/tokens.dart';

const String _approvedFile =
    '/Users/satanshumishra/Documents/DevLabs/fireplace/docs/specs/ship-1-14-canvas.mock/log_flowers.json';

Map<String, dynamic> _approved() =>
    jsonDecode(File(_approvedFile).readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _approvedEntry(LogDrawingCut cut, LogDrawingKind kind) =>
    (_approved()[cut.name] as Map<String, dynamic>)[kind.name]
        as Map<String, dynamic>;

const Map<LogDrawingCut, List<LogDrawingKind>> _cutKinds =
    <LogDrawingCut, List<LogDrawingKind>>{
      LogDrawingCut.small: LogDrawingKind.values,
      LogDrawingCut.smallOnRose: <LogDrawingKind>[LogDrawingKind.note],
      LogDrawingCut.large: LogDrawingKind.values,
      LogDrawingCut.planted: <LogDrawingKind>[
        LogDrawingKind.voice,
        LogDrawingKind.video,
      ],
    };

const Map<String, int> _pathCounts = <String, int>{
  'small.note': 15,
  'small.voice': 26,
  'small.video': 29,
  'smallOnRose.note': 15,
  'large.note': 27,
  'large.voice': 53,
  'large.video': 94,
  'planted.voice': 47,
  'planted.video': 88,
};

const Map<LogDrawingCut, Size> _viewBoxes = <LogDrawingCut, Size>{
  LogDrawingCut.small: Size(100, 96),
  LogDrawingCut.smallOnRose: Size(100, 96),
  LogDrawingCut.large: Size(200, 160),
  LogDrawingCut.planted: Size(200, 190),
};

Widget _app(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: fieldNotesTheme(brightness: brightness),
      home: Material(
        color: const Color(0xFFFFFFFF),
        child: Align(alignment: Alignment.topLeft, child: child),
      ),
    );

Color _alpha(int rgb, double opacity) =>
    Color(0xFF000000 | rgb).withAlpha((opacity * 255).round());

PaintPattern _expectedPaints(
  LogDrawingKind kind,
  LogDrawingCut cut,
  int markRgb,
) {
  final Map<String, dynamic> entry = _approvedEntry(cut, kind);
  final PaintPattern pattern = paints;
  for (final dynamic raw in entry['paths'] as List<dynamic>) {
    final Map<String, dynamic> path = raw as Map<String, dynamic>;
    final String colour = path['colour'] as String;
    final int rgb = switch (colour) {
      'mark' => markRgb,
      'call' => 0xC95F72,
      _ => int.parse(colour.substring(1), radix: 16),
    };
    pattern.path(color: _alpha(rgb, (path['opacity'] as num).toDouble()));
  }
  return pattern;
}

RenderObject _drawingRender(WidgetTester tester) => tester.renderObject(
  find.descendant(
    of: find.byType(LogDrawing),
    matching: find.byType(CustomPaint),
  ),
);

void main() {
  test('each cut draws the approved paths in the approved view box', () {
    final Map<String, dynamic> approved = _approved();
    for (final MapEntry<LogDrawingCut, List<LogDrawingKind>> cut
        in _cutKinds.entries) {
      for (final LogDrawingKind kind in cut.value) {
        final String name = '${cut.key.name}.${kind.name}';
        final LogDrawingArt art = logDrawingArt(kind, cut.key);
        final Map<String, dynamic> entry = _approvedEntry(cut.key, kind);
        final List<dynamic> approvedPaths = entry['paths'] as List<dynamic>;

        expect(art.viewBox, _viewBoxes[cut.key], reason: name);
        expect(art.paths, hasLength(_pathCounts[name]!), reason: name);
        expect(art.paths, hasLength(approvedPaths.length), reason: name);
        for (int i = 0; i < approvedPaths.length; i++) {
          final Map<String, dynamic> approvedPath =
              approvedPaths[i] as Map<String, dynamic>;
          expect(art.paths[i].d, approvedPath['d'], reason: '$name path $i');
          expect(
            art.paths[i].opacity,
            (approvedPath['opacity'] as num).toDouble(),
            reason: '$name path $i',
          );
          expect(
            RegExp(r'[A-Za-z]')
                .allMatches(art.paths[i].d)
                .map((RegExpMatch m) => m.group(0))
                .toSet()
                .difference(<String?>{'M', 'Q', 'Z'}),
            isEmpty,
            reason: '$name path $i',
          );
        }
      }
    }
    expect(approved.keys, contains('planted'));
    expect(
      logDrawingArt(LogDrawingKind.voice, LogDrawingCut.planted).foot,
      const Offset(103, 184),
    );
    expect(
      logDrawingArt(LogDrawingKind.video, LogDrawingCut.planted).foot,
      const Offset(101, 184),
    );
    expect(
      logDrawingArt(LogDrawingKind.note, LogDrawingCut.small).foot,
      isNull,
    );
    expect(
      () => logDrawingArt(LogDrawingKind.voice, LogDrawingCut.smallOnRose),
      throwsArgumentError,
    );
    expect(
      () => logDrawingArt(LogDrawingKind.note, LogDrawingCut.planted),
      throwsArgumentError,
    );
  });

  testWidgets('marks take the palette ink and calls take the rose', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const LogDrawing(kind: LogDrawingKind.voice, cut: LogDrawingCut.small),
      ),
    );
    expect(
      _drawingRender(tester),
      _expectedPaints(LogDrawingKind.voice, LogDrawingCut.small, 0x4A3B2E),
    );

    await tester.pumpWidget(
      _app(
        const LogDrawing(kind: LogDrawingKind.voice, cut: LogDrawingCut.small),
        brightness: Brightness.dark,
      ),
    );
    await tester.pump();
    expect(
      _drawingRender(tester),
      _expectedPaints(LogDrawingKind.voice, LogDrawingCut.small, 0xEDE1E1),
    );

    await tester.pumpWidget(
      _app(
        const LogDrawing(
          kind: LogDrawingKind.note,
          cut: LogDrawingCut.smallOnRose,
        ),
      ),
    );
    expect(
      _drawingRender(tester),
      _expectedPaints(LogDrawingKind.note, LogDrawingCut.smallOnRose, 0xFFFFFF),
    );
  });

  testWidgets('renders every drawing', (WidgetTester tester) async {
    const double scale = 1.5;
    final GlobalKey boundary = GlobalKey();
    Widget drawing(LogDrawingKind kind, LogDrawingCut cut, {Color? backing}) {
      final Size box = _viewBoxes[cut]!;
      return Container(
        color: backing,
        padding: const EdgeInsets.all(8),
        child: LogDrawing(
          kind: kind,
          cut: cut,
          width: box.width * scale,
          height: box.height * scale,
        ),
      );
    }

    final Widget paper = RepaintBoundary(
      key: boundary,
      child: Container(
        color: FieldNotesColors.light.page,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                drawing(LogDrawingKind.note, LogDrawingCut.small),
                drawing(LogDrawingKind.voice, LogDrawingCut.small),
                drawing(LogDrawingKind.video, LogDrawingCut.small),
                drawing(
                  LogDrawingKind.note,
                  LogDrawingCut.smallOnRose,
                  backing: Palette.coral,
                ),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                drawing(LogDrawingKind.note, LogDrawingCut.large),
                drawing(LogDrawingKind.voice, LogDrawingCut.large),
                drawing(LogDrawingKind.video, LogDrawingCut.large),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                drawing(LogDrawingKind.voice, LogDrawingCut.planted),
                drawing(LogDrawingKind.video, LogDrawingCut.planted),
              ],
            ),
          ],
        ),
      ),
    );

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1000, 780);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(paper));

    final RenderRepaintBoundary render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final File target = File('build/ship_1_14/log-drawings.png');
    await tester.runAsync(() async {
      final ui.Image image = await render.toImage();
      final ByteData? bytes = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes!.buffer.asUint8List());
    });
    expect(target.lengthSync(), greaterThan(0));
  });
}
