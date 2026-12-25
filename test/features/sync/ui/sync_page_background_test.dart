import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/features/sync/ui/join_journal_flow.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/features/sync/ui/sync_flow_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';

const Size _phone = Size(384, 832);
const Offset _leftEdgeHalfWay = Offset(1, 416);

final GlobalKey _boundaryKey = GlobalKey();

final class _NoCameras extends CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async =>
      const <CameraDescription>[];
}

Future<void> _pumpPhoneSettings(
  WidgetTester tester,
  Brightness brightness,
) async {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: shellOverrides(skyClock: shellSkyClock),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(
          platform: TargetPlatform.android,
          brightness: brightness,
        ),
        builder: (BuildContext context, Widget? child) =>
            RepaintBoundary(key: _boundaryKey, child: child),
        home: const AppShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey<String>('gear-button')));
  await tester.pumpAndSettle();
}

Future<void> _openSyncRow(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(settingsTabKey(SettingsTab.syncStorage)));
  await tester.pumpAndSettle();
  final Finder row = find.text(label).first;
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

Future<int> _paintedAt(WidgetTester tester, Offset at) async {
  final RenderRepaintBoundary boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final int? argb = await tester.runAsync<int>(() async {
    final ui.Image image = await boundary.toImage();
    final ByteData data = (await image.toByteData())!;
    final int offset = (at.dy.toInt() * image.width + at.dx.toInt()) * 4;
    final int painted =
        data.getUint8(offset + 3) << 24 |
        data.getUint8(offset) << 16 |
        data.getUint8(offset + 1) << 8 |
        data.getUint8(offset + 2);
    image.dispose();
    return painted;
  });
  return argb!;
}

String _hex(int argb) => argb.toRadixString(16).padLeft(8, '0');

void main() {
  testWidgets('the start syncing page has the phone background', (
    WidgetTester tester,
  ) async {
    for (final Brightness brightness in Brightness.values) {
      await _pumpPhoneSettings(tester, brightness);
      final int settings = await _paintedAt(tester, _leftEdgeHalfWay);

      await _openSyncRow(tester, startSyncTitle);
      expect(find.byType(StartSyncFlow), findsOneWidget, reason: '$brightness');
      expect(find.byType(SyncFlowPage), findsOneWidget, reason: '$brightness');
      final int startSyncing = await _paintedAt(tester, _leftEdgeHalfWay);

      expect(
        _hex(startSyncing),
        _hex(settings),
        reason: '$brightness Start syncing against Settings',
      );
    }
  });

  testWidgets('the join page has the phone background', (
    WidgetTester tester,
  ) async {
    final CameraPlatform camera = CameraPlatform.instance;
    CameraPlatform.instance = _NoCameras();
    addTearDown(() => CameraPlatform.instance = camera);
    for (final Brightness brightness in Brightness.values) {
      await _pumpPhoneSettings(tester, brightness);
      final int settings = await _paintedAt(tester, _leftEdgeHalfWay);

      await _openSyncRow(tester, joinTitle);
      await tester.tap(find.byKey(typeWordsInsteadKey));
      await tester.pumpAndSettle();
      expect(find.text(joinTypeTitle), findsOneWidget, reason: '$brightness');
      expect(find.byType(SyncFlowPage), findsOneWidget, reason: '$brightness');
      final int join = await _paintedAt(tester, _leftEdgeHalfWay);

      expect(
        _hex(join),
        _hex(settings),
        reason: '$brightness join page against Settings',
      );
    }
  });
}
