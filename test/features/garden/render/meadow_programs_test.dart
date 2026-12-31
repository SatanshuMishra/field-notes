import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_programs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each meadow shader has every one of its values cleared', () async {
    final MeadowPrograms programs = await MeadowPrograms.load();
    for (final (String name, MeadowProgram program)
        in <(String, MeadowProgram)>[
          ('sky', programs.sky),
          ('land', programs.land),
          ('falls', programs.falls),
          ('light', programs.light),
          ('reflection', programs.reflection),
        ]) {
      final FragmentShader shader = program.zeroedShader();
      addTearDown(shader.dispose);
      expect(
        () => shader.setFloat(program.values, 0),
        throwsRangeError,
        reason: '$name has values that are never cleared',
      );
    }
  });
}
