import 'dart:async';

import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

Widget settingsFeatureHarness(
  Widget child, {
  List<Override> overrides = const <Override>[],
  bool scrollable = true,
}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: FieldNotesColors.light.page,
        body: scrollable
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: child,
              )
            : Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
}

void useWideSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

class FakeSettingsDataController implements SettingsDataController {
  FakeSettingsDataController({
    this.exportResult = const DataActionDismissed(),
    this.resetResult = const DataActionSucceeded(''),
    this.reclaimResult = const DataActionDismissed(),
    this.gate,
  });

  final DataActionResult exportResult;
  final DataActionResult resetResult;
  final DataActionResult reclaimResult;
  final Completer<void>? gate;
  int exportCalls = 0;
  final List<ResetChoice> resetChoices = <ResetChoice>[];
  int reclaimCalls = 0;

  @override
  Future<DataActionResult> export() async {
    exportCalls++;
    await gate?.future;
    return exportResult;
  }

  @override
  Future<DataActionResult> resetApplication(ResetChoice choice) async {
    resetChoices.add(choice);
    await gate?.future;
    return resetResult;
  }

  @override
  Future<DataActionResult> reclaimSpace() async {
    reclaimCalls++;
    await gate?.future;
    return reclaimResult;
  }
}
