import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/meadow_stage_harness.dart';

void main() {
  testWidgets('the stage builds its engine hand-drawn', (
    WidgetTester tester,
  ) async {
    final MeadowStageState state = await pumpMeadowStage(
      tester,
      year: meadowLeapYear(),
    );
    await growMeadow(tester, state);

    expect(state.debugEngine?.handDrawn, isTrue);
  });
}
