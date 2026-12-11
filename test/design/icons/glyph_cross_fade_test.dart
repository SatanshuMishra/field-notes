import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/design/icons/glyph_cross_fade.dart';

const Key _glyphA = ValueKey<String>('a');
const Key _glyphB = ValueKey<String>('b');

Widget _host(Key glyph, {bool disableAnimations = false}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Center(
        child: GlyphCrossFade(
          child: SizedBox.square(key: glyph, dimension: 24),
        ),
      ),
    ),
  );
}

double _opacityOf(WidgetTester tester, Key glyph) {
  return tester
      .widgetList<FadeTransition>(
        find.ancestor(
          of: find.byKey(glyph),
          matching: find.byType(FadeTransition),
        ),
      )
      .fold<double>(
        1,
        (double opacity, FadeTransition fade) => opacity * fade.opacity.value,
      );
}

void main() {
  testWidgets('a changed glyph cross-fades over 160 ms', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_glyphA));
    await tester.pumpWidget(_host(_glyphB));
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byKey(_glyphA), findsOneWidget);
    expect(find.byKey(_glyphB), findsOneWidget);
    final double incoming = _opacityOf(tester, _glyphB);
    expect(incoming, greaterThan(0));
    expect(incoming, lessThan(1));

    await tester.pump(const Duration(milliseconds: 80));

    expect(_opacityOf(tester, _glyphA), 0);
    expect(_opacityOf(tester, _glyphB), 1);

    await tester.pump(const Duration(milliseconds: 1));

    expect(find.byKey(_glyphA), findsNothing);
    expect(find.byKey(_glyphB), findsOneWidget);
    expect(_opacityOf(tester, _glyphB), 1);
  });

  testWidgets('reduced motion swaps the glyph at once', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host(_glyphA, disableAnimations: true));
    await tester.pumpWidget(_host(_glyphB, disableAnimations: true));
    await tester.pump();

    expect(find.byKey(_glyphA), findsNothing);
    expect(find.byKey(_glyphB), findsOneWidget);
    expect(_opacityOf(tester, _glyphB), 1);
  });
}
