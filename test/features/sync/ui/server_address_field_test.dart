import 'package:field_notes/design/focus/field_focus_ring.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/sync/ui/invite_code_field.dart';
import 'package:field_notes/features/sync/ui/server_address_field.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../design/settings_fields/settings_harness.dart';

final Uri _expectedAddress = Uri.parse('https://sync.example.com');

final class _Clipboard {
  _Clipboard(this.text);

  String text;

  Future<Object?> handle(MethodCall call) async {
    return switch (call.method) {
      'Clipboard.getData' => <String, Object?>{'text': text},
      'Clipboard.hasStrings' => <String, Object?>{'value': text.isNotEmpty},
      'Clipboard.setData' => _write(call),
      _ => null,
    };
  }

  Object? _write(MethodCall call) {
    final Map<Object?, Object?> arguments =
        call.arguments as Map<Object?, Object?>;
    text = arguments['text']! as String;
    return null;
  }
}

_Clipboard _standInClipboard(WidgetTester tester, String text) {
  final _Clipboard clipboard = _Clipboard(text);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    clipboard.handle,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return clipboard;
}

Future<TextEditingController> _pumpField(WidgetTester tester) async {
  final TextEditingController controller = TextEditingController();
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    settingsHarness(
      SizedBox(width: 320, child: ServerAddressField(controller: controller)),
    ),
  );
  return controller;
}

Future<void> _pressShortcut(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets('the https part cannot be edited', (WidgetTester tester) async {
    final TextEditingController controller = await _pumpField(tester);

    await tester.enterText(find.byType(EditableText), 'sync.example.com');
    await tester.pump();

    final String typed = controller.text;
    final Uri? typedAddress = readServerAddress(controller.text);

    await _pressShortcut(tester, LogicalKeyboardKey.keyA);
    expect(
      controller.selection,
      const TextSelection(baseOffset: 0, extentOffset: 16),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(typed, 'sync.example.com');
    expect(typedAddress, _expectedAddress);
    expect(controller.text, isEmpty);
    expect(find.text('https://'), findsOneWidget);
    final Text prefix = tester.widget<Text>(find.text('https://'));
    expect(
      prefix.style?.color,
      tester.element(find.text('https://')).colors.muted,
    );
    expect(
      tester.getRect(find.text('https://')).right,
      lessThanOrEqualTo(tester.getRect(find.byType(EditableText)).left),
    );
  });

  testWidgets('a pasted address keeps one prefix', (WidgetTester tester) async {
    final _Clipboard clipboard = _standInClipboard(tester, '');
    final TextEditingController controller = await _pumpField(tester);

    for (final String pasted in const <String>[
      'https://sync.example.com/',
      'http://sync.example.com',
      '  sync.example.com ',
    ]) {
      controller.clear();
      clipboard.text = pasted;
      await tester.tap(find.byType(ServerAddressField));
      await tester.pump();

      await _pressShortcut(tester, LogicalKeyboardKey.keyV);
      await tester.pump();

      expect(controller.text, 'sync.example.com', reason: 'pasted "$pasted"');
      expect(
        readServerAddress(controller.text),
        _expectedAddress,
        reason: 'pasted "$pasted"',
      );
    }
    expect(find.text('https://'), findsOneWidget);
  });

  testWidgets('a field offers to paste', (WidgetTester tester) async {
    _standInClipboard(tester, 'https://sync.example.com');

    Future<void> longPress() async {
      await tester.longPress(find.byType(ServerAddressField));
    }

    Future<void> rightClick() async {
      await tester.tap(
        find.byType(ServerAddressField),
        buttons: kSecondaryMouseButton,
        kind: PointerDeviceKind.mouse,
      );
    }

    final Map<TargetPlatform, Future<void> Function()> openMenu =
        <TargetPlatform, Future<void> Function()>{
          TargetPlatform.android: longPress,
          TargetPlatform.windows: rightClick,
          TargetPlatform.macOS: rightClick,
        };

    try {
      for (final MapEntry<TargetPlatform, Future<void> Function()> platform
          in openMenu.entries) {
        debugDefaultTargetPlatformOverride = platform.key;
        await tester.pumpWidget(const SizedBox.shrink());
        final TextEditingController controller = await _pumpField(tester);

        await platform.value();
        await tester.pumpAndSettle();

        expect(find.text('Paste'), findsOneWidget, reason: '${platform.key}');
        await tester.tap(find.text('Paste'));
        await tester.pumpAndSettle();

        expect(controller.text, 'sync.example.com', reason: '${platform.key}');
        expect(find.text('Paste'), findsNothing, reason: '${platform.key}');
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a focused sync field shows the ink focus ring', (
    WidgetTester tester,
  ) async {
    final TextEditingController address = TextEditingController();
    final TextEditingController invite = TextEditingController();
    addTearDown(address.dispose);
    addTearDown(invite.dispose);
    await tester.pumpWidget(
      settingsHarness(
        SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ServerAddressField(controller: address),
              const SizedBox(height: 24),
              InviteCodeField(controller: invite),
            ],
          ),
        ),
      ),
    );
    expect(find.byKey(fieldFocusRingKey), findsNothing);

    for (final Type field in <Type>[ServerAddressField, InviteCodeField]) {
      await tester.tap(
        find.descendant(
          of: find.byType(field),
          matching: find.byType(EditableText),
        ),
      );
      await tester.pump();

      final Finder ring = find.descendant(
        of: find.byType(field),
        matching: find.byKey(fieldFocusRingKey),
      );
      expect(ring, findsOneWidget, reason: '$field');
      final BoxDecoration decoration =
          tester.widget<DecoratedBox>(ring).decoration as BoxDecoration;
      final Border border = decoration.border! as Border;
      expect(border.top.color, FieldNotesColors.light.ink, reason: '$field');
      expect(
        _contrast(border.top.color, FieldNotesColors.light.cardBright),
        greaterThanOrEqualTo(3),
        reason: '$field',
      );
      final Rect box = tester.getRect(
        find.descendant(
          of: find.byType(field),
          matching: find.byType(SettingsTextField),
        ),
      );
      expect(tester.getRect(ring).contains(box.topLeft), isTrue);
      expect(tester.getRect(ring).contains(box.bottomRight), isTrue);
    }
    expect(find.byKey(fieldFocusRingKey), findsOneWidget);
  });
}

double _contrast(Color a, Color b) {
  final double lighter = a.computeLuminance() > b.computeLuminance()
      ? a.computeLuminance()
      : b.computeLuminance();
  final double darker = a.computeLuminance() > b.computeLuminance()
      ? b.computeLuminance()
      : a.computeLuminance();
  return (lighter + 0.05) / (darker + 0.05);
}
