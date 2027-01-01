import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

import 'support/meadow_shot.dart';

const Size _box = Size(1920, 1080);

void main() {
  test(
    'the lake mirrors the ridges anew only when the light changes',
    () async {
      final MeadowShot shot = await MeadowShot.open(_box);
      for (int frame = 0; frame < 6; frame++) {
        await shot.take(time: frame / 60);
      }
      expect(shot.engine.reflectionsMade, 1);
      for (int hour = 0; hour < 24; hour++) {
        await shot.take(hour: hour);
      }
      expect(shot.engine.reflectionsMade, lessThanOrEqualTo(25));
    },
    timeout: Timeout.none,
  );
}
