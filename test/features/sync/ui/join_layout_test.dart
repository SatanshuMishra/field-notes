import 'dart:async';
import 'dart:ui' as ui;

import 'package:camera_macos/camera_macos.dart' show CameraImageData;
import 'package:camera_platform_interface/camera_platform_interface.dart'
    hide CameraImageData;
import 'package:field_notes/app/shell/app_shell.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/sync/pairing/pairing_code.dart';
import 'package:field_notes/features/sync/ui/join_journal_flow.dart';
import 'package:field_notes/features/sync/ui/join_window.dart';
import 'package:field_notes/features/sync/ui/mac_code_scanner.dart';
import 'package:field_notes/features/sync/ui/pairing_word_fields.dart';
import 'package:field_notes/features/sync/ui/server_address_field.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/support/app_shell_harness.dart';

const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 800);
const double _nearEdge = 12;

final GlobalKey _boundaryKey = GlobalKey();

final class _NoCameras extends CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async =>
      const <CameraDescription>[];
}

final class _StillMacCamera implements MacScannerCamera {
  final Completer<CameraImageData?> _never = Completer<CameraImageData?>();

  @override
  Widget preview() => const SizedBox.expand();

  @override
  Future<void> start() async {}

  @override
  Future<CameraImageData?> takeFrame() => _never.future;

  @override
  Future<void> stop() async {
    if (!_never.isCompleted) {
      _never.complete(null);
    }
  }
}

class _Host {
  late BuildContext context;
}

void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app({
  required TargetPlatform platform,
  required Brightness brightness,
  required Widget home,
}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: fieldNotesTheme(platform: platform, brightness: brightness),
  builder: (BuildContext context, Widget? child) =>
      RepaintBoundary(key: _boundaryKey, child: child),
  home: home,
);

Future<void> _openJoin(
  WidgetTester tester, {
  required TargetPlatform platform,
  Brightness brightness = Brightness.light,
}) async {
  final _Host host = _Host();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      child: _app(
        platform: platform,
        brightness: brightness,
        home: Builder(
          builder: (BuildContext context) {
            host.context = context;
            return const Scaffold(body: SizedBox.expand());
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  unawaited(
    showSyncFlow<bool>(
      host.context,
      builder: (BuildContext _) =>
          JoinJournalFlow(macCamera: _StillMacCamera()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpAppWindow(
  WidgetTester tester, {
  required TargetPlatform platform,
  required Brightness brightness,
}) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: shellOverrides(skyClock: shellSkyClock),
      child: _app(
        platform: platform,
        brightness: brightness,
        home: const AppShell(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _onPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

Rect _cardAround(WidgetTester tester, Finder inside) => tester.getRect(
  find.ancestor(of: inside, matching: find.byType(SyncFlowPanel)).first,
);

void _expectAddressAboveWords(WidgetTester tester, String reason) {
  final Finder address = find.byType(ServerAddressField);
  final Finder words = find.byType(PairingWordFields);
  expect(address, findsOneWidget, reason: reason);
  expect(words, findsOneWidget, reason: reason);
  final Finder addressCard = find
      .ancestor(of: address, matching: find.byType(SyncFlowPanel))
      .first;
  final Finder wordsCard = find
      .ancestor(of: words, matching: find.byType(SyncFlowPanel))
      .first;
  expect(
    find.descendant(of: addressCard, matching: words),
    findsNothing,
    reason: '$reason: the words share the address card',
  );
  expect(
    find.descendant(of: wordsCard, matching: address),
    findsNothing,
    reason: '$reason: the address shares the words card',
  );
  final Rect addressRect = _cardAround(tester, address);
  final Rect wordsRect = _cardAround(tester, words);
  expect(
    addressRect.bottom,
    lessThan(wordsRect.top),
    reason: '$reason: address card $addressRect, words card $wordsRect',
  );
  expect(addressRect.left, wordsRect.left, reason: reason);
  expect(addressRect.right, wordsRect.right, reason: reason);
  expect(
    find.descendant(of: addressCard, matching: find.byType(EditableText)),
    findsOneWidget,
    reason: reason,
  );
  expect(
    find.descendant(of: wordsCard, matching: find.byType(EditableText)),
    findsNWidgets(pairingWordCount),
    reason: reason,
  );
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

Future<List<String>> _rightEdge(WidgetTester tester) async {
  const double x = 1280 - _nearEdge;
  const double belowTitleBar = 60;
  return <String>[
    _hex(await _paintedAt(tester, const Offset(x, belowTitleBar))),
    _hex(await _paintedAt(tester, Offset(x, _desktop.height - _nearEdge))),
  ];
}

void main() {
  testWidgets('the address card sits above the words card', (
    WidgetTester tester,
  ) async {
    final CameraPlatform camera = CameraPlatform.instance;
    CameraPlatform.instance = _NoCameras();
    addTearDown(() => CameraPlatform.instance = camera);

    await _onPlatform(TargetPlatform.android, () async {
      _useSurface(tester, _phone);
      await _openJoin(tester, platform: TargetPlatform.android);
      await tester.tap(find.byKey(typeWordsInsteadKey));
      await tester.pumpAndSettle();
      expect(find.text(joinTypeTitle), findsOneWidget);
      expect(find.text(joinScanKicker), findsOneWidget);
      _expectAddressAboveWords(tester, 'phone');
      expect(find.text(joinScanInsteadLabel), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.windows,
      TargetPlatform.macOS,
    ]) {
      await _onPlatform(platform, () async {
        _useSurface(tester, _desktop);
        await _openJoin(tester, platform: platform);
        expect(find.byType(JoinWindow), findsOneWidget, reason: '$platform');
        _expectAddressAboveWords(tester, '$platform window');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('the desktop join window has the app background', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.windows,
      TargetPlatform.macOS,
    ]) {
      for (final Brightness brightness in Brightness.values) {
        await _onPlatform(platform, () async {
          final String reason = '$platform $brightness';
          _useSurface(tester, _desktop);
          await _pumpAppWindow(
            tester,
            platform: platform,
            brightness: brightness,
          );
          final List<String> app = await _rightEdge(tester);

          await _openJoin(tester, platform: platform, brightness: brightness);
          expect(find.byType(JoinWindow), findsOneWidget, reason: reason);
          final List<String> join = await _rightEdge(tester);

          expect(join, app, reason: '$reason join window against the app');
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  });
}
