import 'dart:typed_data';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/render/meadow_picture.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const int _renderTurns = 3000;

final MeadowYear _year = MeadowYear.build(
  days: const <Day>[],
  entryCounts: const <String, int>{},
  year: 2026,
  today: DateTime(2026, 6, 10),
);

Size _pngSize(Uint8List png) {
  final ByteData header = ByteData.sublistView(png, 16, 24);
  return Size(header.getUint32(0).toDouble(), header.getUint32(4).toDouble());
}

Future<Uint8List?> _renderThrough(
  WidgetTester tester,
  MeadowPictureRenderer renderer,
) async {
  await tester.pumpWidget(const SizedBox());
  Uint8List? png;
  Object? failure;
  renderer
      .render(
        year: _year,
        seed: 7,
        sky: skySceneAt(DateTime.utc(2026, 6, 10, 18), 53.55, -113.4667),
        morning: false,
      )
      .then<void>(
        (Uint8List bytes) => png = bytes,
        onError: (Object error) => failure = error,
      );
  for (
    int turn = 0;
    turn < _renderTurns && png == null && failure == null;
    turn++
  ) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  expect(failure, isNull);
  return png;
}

void main() {
  for (final String which in <String>['first', 'next']) {
    testWidgets('a picture rendered in the $which test reaches its caller', (
      WidgetTester tester,
    ) async {
      final Uint8List? png = await _renderThrough(
        tester,
        MeadowPictureRenderer(),
      );

      expect(png, isNotNull, reason: 'the render never finished');
      expect(_pngSize(png!), const Size(4200, 1920));
    });
  }

  testWidgets('one renderer finishes two pictures one after the other', (
    WidgetTester tester,
  ) async {
    final MeadowPictureRenderer renderer = MeadowPictureRenderer();

    expect(await _renderThrough(tester, renderer), isNotNull);
    expect(await _renderThrough(tester, renderer), isNotNull);
  });
}
