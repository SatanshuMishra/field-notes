import 'package:field_notes/design/focus/field_focus_ring.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'start_sync_flow.dart';

const String inviteCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const int inviteCodeLength = 16;
const int inviteCodeGroupLength = 4;
const String inviteCodeSeparator = '-';
const String inviteCodeFieldHint = 'XXXX-XXXX-XXXX-XXXX';
const String inviteCodeMisreadMessage = 'Codes never use 0, 1, I or O.';

const String _misreadCharacters = '01IOio';

final RegExp _wholeInviteCode = RegExp(
  r'(?<![\p{L}\p{N}])'
  r'([A-HJ-NP-Za-hj-np-z2-9]{4})[ \-]?'
  r'([A-HJ-NP-Za-hj-np-z2-9]{4})[ \-]?'
  r'([A-HJ-NP-Za-hj-np-z2-9]{4})[ \-]?'
  r'([A-HJ-NP-Za-hj-np-z2-9]{4})'
  r'(?![\p{L}\p{N}])',
  unicode: true,
);

enum InviteCodeEntry { accepted, misread, refused, removed }

String? _codeCharacter(String character) {
  final String capital = character.length == 1 && _isAsciiSmall(character)
      ? character.toUpperCase()
      : character;
  return capital.length == 1 && inviteCodeAlphabet.contains(capital)
      ? capital
      : null;
}

bool _isAsciiSmall(String character) {
  final int unit = character.codeUnitAt(0);
  return unit >= 0x61 && unit <= 0x7a;
}

List<String> _characters(String text) => <String>[
  for (int index = 0; index < text.length; index++) text[index],
];

String _codeCharactersOf(String text) =>
    _characters(text).map(_codeCharacter).whereType<String>().join();

String formatInviteCode(String codeCharacters) => <String>[
  for (
    int start = 0;
    start < codeCharacters.length;
    start += inviteCodeGroupLength
  )
    codeCharacters.substring(
      start,
      (start + inviteCodeGroupLength).clamp(0, codeCharacters.length),
    ),
].join(inviteCodeSeparator);

bool isCompleteInviteCode(String fieldText) =>
    _codeCharactersOf(fieldText).length == inviteCodeLength;

int _formattedOffset(int codeCharactersBefore) => codeCharactersBefore == 0
    ? 0
    : codeCharactersBefore +
          (codeCharactersBefore - 1) ~/ inviteCodeGroupLength;

final class _Edit {
  const _Edit({required this.inserted});

  factory _Edit.between(String before, String after) {
    final int shorter = before.length < after.length
        ? before.length
        : after.length;
    int prefix = 0;
    while (prefix < shorter && before[prefix] == after[prefix]) {
      prefix++;
    }
    int suffix = 0;
    while (suffix < shorter - prefix &&
        before[before.length - 1 - suffix] ==
            after[after.length - 1 - suffix]) {
      suffix++;
    }
    return _Edit(inserted: after.substring(prefix, after.length - suffix));
  }

  final String inserted;

  bool get addsSeveral => inserted.length > 1;

  bool get carriesMisread =>
      _characters(inserted).any(_misreadCharacters.contains);

  bool get carriesCodeCharacter =>
      _characters(inserted).any((String c) => _codeCharacter(c) != null);

  String? get wholeCode {
    final RegExpMatch? match = _wholeInviteCode.firstMatch(inserted);
    if (match == null) {
      return null;
    }
    return <String>[
      for (int group = 1; group <= 4; group++) match.group(group)!,
    ].join().toUpperCase();
  }
}

final class _Shaped {
  const _Shaped({
    required this.codeCharacters,
    required this.baseBefore,
    required this.extentBefore,
  });

  factory _Shaped.of(TextEditingValue value) {
    int countBefore(int offset) => _codeCharactersOf(
      value.text.substring(0, offset.clamp(0, value.text.length)),
    ).length;
    final TextSelection selection = value.selection;
    final int end = value.text.length;
    return _Shaped(
      codeCharacters: _codeCharactersOf(value.text),
      baseBefore: countBefore(selection.isValid ? selection.baseOffset : end),
      extentBefore: countBefore(
        selection.isValid ? selection.extentOffset : end,
      ),
    );
  }

  final String codeCharacters;
  final int baseBefore;
  final int extentBefore;

  _Shaped withoutCharacterAt(int index) => _Shaped(
    codeCharacters:
        codeCharacters.substring(0, index) +
        codeCharacters.substring(index + 1),
    baseBefore: index,
    extentBefore: index,
  );

  _Shaped cappedAtCodeLength() {
    if (codeCharacters.length <= inviteCodeLength) {
      return this;
    }
    return _Shaped(
      codeCharacters: codeCharacters.substring(0, inviteCodeLength),
      baseBefore: baseBefore.clamp(0, inviteCodeLength),
      extentBefore: extentBefore.clamp(0, inviteCodeLength),
    );
  }

  TextEditingValue toValue() => TextEditingValue(
    text: formatInviteCode(codeCharacters),
    selection: TextSelection(
      baseOffset: _formattedOffset(baseBefore),
      extentOffset: _formattedOffset(extentBefore),
    ),
  );
}

_Shaped _throughSeparator(
  TextEditingValue oldValue,
  TextEditingValue newValue,
  _Shaped shaped,
) {
  final bool onlySeparatorGone =
      newValue.text.length < oldValue.text.length &&
      shaped.codeCharacters == _codeCharactersOf(oldValue.text) &&
      newValue.selection.isCollapsed &&
      oldValue.selection.isCollapsed;
  if (!onlySeparatorGone) {
    return shaped;
  }
  final bool backwards =
      oldValue.selection.baseOffset > newValue.selection.baseOffset;
  final int at = shaped.baseBefore;
  if (backwards && at > 0) {
    return shaped.withoutCharacterAt(at - 1);
  }
  if (!backwards && at < shaped.codeCharacters.length) {
    return shaped.withoutCharacterAt(at);
  }
  return shaped;
}

final class InviteCodeFormatter extends TextInputFormatter {
  const InviteCodeFormatter({this.onEntry});

  final ValueChanged<InviteCodeEntry>? onEntry;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final _Edit edit = _Edit.between(oldValue.text, newValue.text);
    final String? wholeCode = edit.addsSeveral ? edit.wholeCode : null;
    if (wholeCode != null) {
      onEntry?.call(InviteCodeEntry.accepted);
      return TextEditingValue(
        text: formatInviteCode(wholeCode),
        selection: TextSelection.collapsed(
          offset: _formattedOffset(inviteCodeLength),
        ),
      );
    }
    final String before = _codeCharactersOf(oldValue.text);
    final _Shaped arrived = _throughSeparator(
      oldValue,
      newValue,
      _Shaped.of(newValue),
    );
    final bool overflowsFullCode =
        before.length >= inviteCodeLength &&
        arrived.codeCharacters.length > before.length;
    final TextEditingValue formatted = overflowsFullCode
        ? _Shaped.of(oldValue).toValue()
        : arrived.cappedAtCodeLength().toValue();
    onEntry?.call(_entryOf(edit, overflowsFullCode));
    return formatted;
  }

  InviteCodeEntry _entryOf(_Edit edit, bool overflowsFullCode) {
    if (edit.inserted.isEmpty) {
      return InviteCodeEntry.removed;
    }
    if (edit.carriesMisread) {
      return InviteCodeEntry.misread;
    }
    if (edit.carriesCodeCharacter && !overflowsFullCode) {
      return InviteCodeEntry.accepted;
    }
    return InviteCodeEntry.refused;
  }
}

class InviteCodeField extends StatefulWidget {
  const InviteCodeField({
    super.key,
    required this.controller,
    this.semanticLabel = inviteCodeLabel,
    this.enabled = true,
    this.onCompleteChanged,
  });

  final TextEditingController controller;
  final String semanticLabel;
  final bool enabled;
  final ValueChanged<bool>? onCompleteChanged;

  @override
  State<InviteCodeField> createState() => _InviteCodeFieldState();
}

class _InviteCodeFieldState extends State<InviteCodeField> {
  late final InviteCodeFormatter _formatter = InviteCodeFormatter(
    onEntry: _handleEntry,
  );
  bool _showsMisread = false;
  late bool _complete = isCompleteInviteCode(widget.controller.text);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleText);
  }

  @override
  void didUpdateWidget(covariant InviteCodeField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleText);
      widget.controller.addListener(_handleText);
      _handleText();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleText);
    super.dispose();
  }

  void _handleText() {
    final bool complete = isCompleteInviteCode(widget.controller.text);
    if (complete != _complete) {
      _complete = complete;
      widget.onCompleteChanged?.call(complete);
    }
  }

  void _handleEntry(InviteCodeEntry entry) {
    final bool showsMisread = switch (entry) {
      InviteCodeEntry.misread => true,
      InviteCodeEntry.accepted => false,
      InviteCodeEntry.refused || InviteCodeEntry.removed => _showsMisread,
    };
    if (showsMisread != _showsMisread) {
      setState(() => _showsMisread = showsMisread);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldFocusRing(
          child: SettingsTextField(
            controller: widget.controller,
            hintText: inviteCodeFieldHint,
            semanticLabel: widget.semanticLabel,
            enabled: widget.enabled,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            inputFormatters: <TextInputFormatter>[_formatter],
            style: context.textStyles.bodySans.copyWith(
              fontFamily: TypographyTokens.mono,
            ),
          ),
        ),
        if (_showsMisread) ...<Widget>[
          const SizedBox(height: 8),
          const SyncFlowError(message: inviteCodeMisreadMessage),
        ],
      ],
    );
  }
}
