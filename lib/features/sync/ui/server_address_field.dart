import 'package:field_notes/design/focus/field_focus_ring.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'start_sync_flow.dart';

const String serverAddressPrefix = 'https://';
const String serverAddressFieldHint = 'sync.example.com';

Uri? readServerAddress(String fieldText) =>
    parseServerAddress('$serverAddressPrefix$fieldText');

final RegExp _leadingSchemes = RegExp(
  r'^(?:\s*https?://)+',
  caseSensitive: false,
);

class ServerAddressPrefixFormatter extends TextInputFormatter {
  const ServerAddressPrefixFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String arrived = newValue.text;
    final String withoutScheme = arrived.replaceFirst(_leadingSchemes, '');
    final String withoutLeadingSpace = withoutScheme.trimLeft();
    final int removedInFront = arrived.length - withoutLeadingSpace.length;
    final String trimmed = withoutLeadingSpace.trimRight();
    final bool arrivedAtOnce = arrived.length > oldValue.text.length + 1;
    final String cleaned = arrivedAtOnce && trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    if (cleaned == arrived) {
      return newValue;
    }
    int shifted(int offset) =>
        (offset - removedInFront).clamp(0, cleaned.length);
    return TextEditingValue(
      text: cleaned,
      selection: TextSelection(
        baseOffset: shifted(newValue.selection.baseOffset),
        extentOffset: shifted(newValue.selection.extentOffset),
      ),
    );
  }
}

class ServerAddressField extends StatelessWidget {
  const ServerAddressField({
    super.key,
    required this.controller,
    this.semanticLabel = serverAddressLabel,
    this.hintText = serverAddressFieldHint,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.errorText,
  });

  final TextEditingController controller;
  final String semanticLabel;
  final String? hintText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final String? error = errorText;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FieldFocusRing(
          child: SettingsTextField(
            controller: controller,
            prefixText: serverAddressPrefix,
            hintText: hintText,
            semanticLabel: semanticLabel,
            enabled: enabled,
            focusNode: focusNode,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            autocorrect: false,
            enableSuggestions: false,
            inputFormatters: const <TextInputFormatter>[
              ServerAddressPrefixFormatter(),
            ],
            onChanged: onChanged,
            onSubmitted: onSubmitted,
          ),
        ),
        if (error != null) ...<Widget>[
          const SizedBox(height: 8),
          SyncFlowError(message: error),
        ],
      ],
    );
  }
}
