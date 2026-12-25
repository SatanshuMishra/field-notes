import 'package:field_notes/features/sync/ui/invite_code_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../design/settings_fields/settings_harness.dart';

const String _misreadNote = 'Codes never use 0, 1, I or O.';

final class _Clipboard {
  _Clipboard(this.text);

  String text;

  Future<Object?> handle(MethodCall call) async {
    return switch (call.method) {
      'Clipboard.getData' => <String, Object?>{'text': text},
      'Clipboard.hasStrings' => <String, Object?>{'value': text.isNotEmpty},
      _ => null,
    };
  }
}

_Clipboard _standInClipboard(WidgetTester tester) {
  final _Clipboard clipboard = _Clipboard('');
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

Future<TextEditingController> _pumpField(
  WidgetTester tester, {
  TextEditingValue value = TextEditingValue.empty,
  ValueChanged<bool>? onCompleteChanged,
}) async {
  final TextEditingController controller = TextEditingController.fromValue(
    value,
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    settingsHarness(
      SizedBox(
        width: 328,
        child: InviteCodeField(
          controller: controller,
          onCompleteChanged: onCompleteChanged,
        ),
      ),
    ),
  );
  await tester.showKeyboard(find.byType(EditableText));
  return controller;
}

Future<void> _type(
  WidgetTester tester,
  TextEditingController controller,
  String character,
) async {
  final TextEditingValue current = controller.value;
  final TextSelection selection = current.selection.isValid
      ? current.selection
      : TextSelection.collapsed(offset: current.text.length);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(
      text: current.text.replaceRange(
        selection.start,
        selection.end,
        character,
      ),
      selection: TextSelection.collapsed(
        offset: selection.start + character.length,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _backspace(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
  await tester.pump();
}

Future<void> _paste(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

TextEditingValue _holding(String text, int cursor) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor),
);

void main() {
  testWidgets('a typed code becomes capitals in groups of four', (
    WidgetTester tester,
  ) async {
    final TextEditingController controller = await _pumpField(tester);

    for (final String character in 'abcdefgh'.split('')) {
      await _type(tester, controller, character);
    }
    final TextEditingValue typed = controller.value;

    for (int press = 0; press < 3; press++) {
      await _backspace(tester);
    }

    expect(typed.text, 'ABCD-EFGH');
    expect(typed.selection, const TextSelection.collapsed(offset: 9));
    expect(controller.text, 'ABCD-E');
    expect(controller.selection, const TextSelection.collapsed(offset: 6));

    await _backspace(tester);
    expect(controller.text, 'ABCD');
    expect(controller.selection, const TextSelection.collapsed(offset: 4));
  });

  testWidgets('characters codes never use are refused', (
    WidgetTester tester,
  ) async {
    const List<String> misread = <String>['0', '1', 'I', 'O', 'i', 'o'];
    const List<String> quiet = <String>['^', '#', ' ', '-', 'é'];

    for (final String character in <String>[...misread, ...quiet]) {
      final TextEditingController controller = await _pumpField(
        tester,
        value: _holding('AB', 2),
      );

      await _type(tester, controller, character);

      expect(controller.text, 'AB', reason: 'typed "$character"');
      expect(
        find.text(_misreadNote),
        misread.contains(character) ? findsOneWidget : findsNothing,
        reason: 'typed "$character"',
      );
    }
  });

  testWidgets('a pasted code is cleaned and formatted', (
    WidgetTester tester,
  ) async {
    final _Clipboard clipboard = _standInClipboard(tester);
    final TextEditingController controller = await _pumpField(tester);

    final Map<String, String> shownFor = <String, String>{
      'abcd efgh jkmn pq23': 'ABCD-EFGH-JKMN-PQ23',
      'ABCD-EFGH-JKMN-PQ23': 'ABCD-EFGH-JKMN-PQ23',
      'Your code: abcd-efgh-jkmn-pq23': 'ABCD-EFGH-JKMN-PQ23',
      'ABCDEFGHJKMNPQRSTUVW': 'ABCD-EFGH-JKMN-PQRS',
    };

    for (final MapEntry<String, String> paste in shownFor.entries) {
      controller.clear();
      clipboard.text = paste.key;
      await tester.tap(find.byType(InviteCodeField));
      await tester.pump();

      await _paste(tester);

      expect(controller.text, paste.value, reason: 'pasted "${paste.key}"');
    }
    expect(find.text(_misreadNote), findsNothing);
  });

  testWidgets('an edit in the middle keeps the cursor after its character', (
    WidgetTester tester,
  ) async {
    final TextEditingController controller = await _pumpField(
      tester,
      value: _holding('ABCD-EFGH', 2),
    );

    await _type(tester, controller, 'x');
    final TextEditingValue inserted = controller.value;

    controller.value = _holding(controller.text, 5);
    await tester.pump();
    await _backspace(tester);

    expect(inserted.text, 'ABXC-DEFG-H');
    expect(inserted.selection, const TextSelection.collapsed(offset: 3));
    expect(controller.text, 'ABXD-EFGH');
    expect(controller.selection, const TextSelection.collapsed(offset: 3));
  });

  testWidgets('the misread note stays until a character is accepted', (
    WidgetTester tester,
  ) async {
    final TextEditingController controller = await _pumpField(
      tester,
      value: _holding('AB', 2),
    );

    await _type(tester, controller, 'O');
    await _type(tester, controller, '^');
    final bool shownAfterQuietRefusal = find
        .text(_misreadNote)
        .evaluate()
        .isNotEmpty;
    await _type(tester, controller, 'c');

    expect(shownAfterQuietRefusal, isTrue);
    expect(controller.text, 'ABC');
    expect(find.text(_misreadNote), findsNothing);
  });

  testWidgets('the field tells its parent when the code is complete', (
    WidgetTester tester,
  ) async {
    final List<bool> told = <bool>[];
    final _Clipboard clipboard = _standInClipboard(tester);
    final TextEditingController controller = await _pumpField(
      tester,
      onCompleteChanged: told.add,
    );

    clipboard.text = 'abcd efgh jkmn pq23';
    await tester.tap(find.byType(InviteCodeField));
    await tester.pump();
    await _paste(tester);
    await _type(tester, controller, 'z');
    await _backspace(tester);

    expect(controller.text, 'ABCD-EFGH-JKMN-PQ2');
    expect(told, <bool>[true, false]);
  });
}
