import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/features/capture/immersive/capture_button.dart';
import 'package:field_notes/features/capture/immersive/immersive.dart';

const double _frame = 1 / 60;

void main() {
  test(
    'the kept stage reads Kept as, shows a tick and lets the device sleep',
    () {
      for (final ShellLayout layout in ShellLayout.values) {
        expect(StagePhase.kept.statusText(layout: layout), 'Kept as');
      }
      expect(StagePhase.kept.holdsDeviceAwake, isFalse);
      expect(
        captureButtonForm(StagePhase.kept, canPause: true),
        CaptureButtonForm.kept,
      );
      expect(
        captureButtonForm(StagePhase.kept, canPause: false),
        CaptureButtonForm.kept,
      );
    },
  );

  test('comets settle where they are when the take is kept', () {
    final CometsModel model = CometsModel(
      size: const Size(400, 400),
      orbRadius: 60,
      random: math.Random(7),
      stage: VoiceLevelStage.recording,
    );
    for (int frame = 0; frame < 120; frame++) {
      model.advance(_frame);
    }
    model.stage = VoiceLevelStage.settled;
    for (int frame = 0; frame < 60; frame++) {
      model.advance(_frame);
    }
    final List<double> before = <double>[
      for (final Comet comet in model.comets) comet.angle,
    ];
    model.advance(1);
    expect(<double>[
      for (final Comet comet in model.comets) comet.angle,
    ], before);
    for (final Comet comet in model.comets) {
      expect(comet.segments, isEmpty, reason: 'comet ${comet.index}');
    }
  });
}
