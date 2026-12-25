import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Finder findTooltip(String message) => find.byWidgetPredicate(
  (Widget widget) => switch (widget) {
    Tooltip(excludeFromSemantics: true) => _shownBy(widget) == message,
    Tooltip() when _shownBy(widget).isEmpty => message.isEmpty,
    RawTooltip(:final String? semanticsTooltip) => semanticsTooltip == message,
    _ => false,
  },
  description: 'tooltip "$message"',
);

String _shownBy(Tooltip tooltip) =>
    tooltip.message ?? tooltip.richMessage?.toPlainText() ?? '';
