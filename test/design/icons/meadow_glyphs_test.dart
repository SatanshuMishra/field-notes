import 'dart:io';

import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/design/icons/nav_icons.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const double _boundsTolerance = 0.01;
const String _glyphFile = 'lib/design/icons/meadow_glyphs.dart';
final RegExp _glyphDeclaration = RegExp(
  r'^(?:final Path|Path) (meadow\w+)|^class (MeadowGlyph|MeadowStrokePainter)\b',
  multiLine: true,
);

Future<List<Invocation>> _paintedPaths(
  WidgetTester tester,
  Widget subject,
) async {
  await tester.pumpWidget(Center(child: subject));
  final CustomPaint paint = tester.widget<CustomPaint>(
    find.byType(CustomPaint),
  );
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, tester.getSize(find.byType(CustomPaint)));
  return <Invocation>[
    for (final RecordedInvocation recorded in canvas.invocations)
      if (recorded.invocation.memberName == #drawPath) recorded.invocation,
  ];
}

void main() {
  testWidgets('the Meadow nav icon draws the bloom on a hill', (
    WidgetTester tester,
  ) async {
    final List<Invocation> drawn = await _paintedPaths(
      tester,
      const NavIcon(glyph: NavGlyph.garden, color: Palette.coral, size: 24),
    );

    final Rect painted = (drawn.single.positionalArguments[0] as Path)
        .getBounds();
    final Rect bloom = meadowBloomOnHillGlyph().getBounds();
    final Paint stroke = drawn.single.positionalArguments[1] as Paint;
    expect(painted.left, closeTo(bloom.left, _boundsTolerance));
    expect(painted.top, closeTo(bloom.top, _boundsTolerance));
    expect(painted.right, closeTo(bloom.right, _boundsTolerance));
    expect(painted.bottom, closeTo(bloom.bottom, _boundsTolerance));
    expect(painted.left, closeTo(2, _boundsTolerance));
    expect(painted.right, closeTo(22, _boundsTolerance));
    expect(stroke.style, PaintingStyle.stroke);
    expect(stroke.strokeWidth, NavIconPainter.defaultStrokeWidth);
  });

  testWidgets('a meadow glyph strokes its path at the size, width and colour', (
    WidgetTester tester,
  ) async {
    final List<Invocation> drawn = await _paintedPaths(
      tester,
      MeadowGlyph(
        path: meadowShuffle,
        size: 15,
        stroke: 2.2,
        color: Palette.coral,
      ),
    );

    final Paint stroke = drawn.single.positionalArguments[1] as Paint;
    expect(tester.getSize(find.byType(MeadowGlyph)), const Size.square(15));
    expect(drawn.single.positionalArguments[0], same(meadowShuffle));
    expect(stroke.style, PaintingStyle.stroke);
    expect(stroke.strokeWidth, closeTo(2.2, _boundsTolerance));
    expect(stroke.color.toARGB32(), Palette.coral.toARGB32());
  });

  test(
    'every meadow glyph and its stroke painter live in the one design file',
    () {
      final List<String> elsewhere = <String>[
        for (final FileSystemEntity entity in Directory(
          'lib',
        ).listSync(recursive: true))
          if (entity is File &&
              entity.path.endsWith('.dart') &&
              entity.path != _glyphFile)
            for (final RegExpMatch match in _glyphDeclaration.allMatches(
              entity.readAsStringSync(),
            ))
              '${entity.path}: ${match.group(1) ?? match.group(2)}',
      ];

      expect(elsewhere, isEmpty);
    },
  );
}
