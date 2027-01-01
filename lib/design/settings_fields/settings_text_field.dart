import 'package:flutter/foundation.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../interaction/hover_fill.dart';
import '../tokens/tokens.dart';

class SettingsTextField extends StatefulWidget {
  const SettingsTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.semanticLabel,
    this.focusNode,
    this.textInputAction,
    this.onSubmitted,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enableIMEPersonalizedLearning = true,
    this.prefixText,
    this.inputFormatters = const <TextInputFormatter>[],
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.lineBreaksAsSpaces = false,
  });

  final TextEditingController controller;
  final String? hintText;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final String? semanticLabel;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool enableIMEPersonalizedLearning;
  final String? prefixText;
  final List<TextInputFormatter> inputFormatters;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final bool lineBreaksAsSpaces;

  @override
  State<SettingsTextField> createState() => _SettingsTextFieldState();
}

final TextInputFormatter _lineBreaksToSpaces = FilteringTextInputFormatter(
  RegExp(r'\r\n|\r|\n'),
  allow: false,
  replacementString: ' ',
);

TextSelectionControls _platformSelectionControls() =>
    switch (defaultTargetPlatform) {
      TargetPlatform.android ||
      TargetPlatform.fuchsia => materialTextSelectionHandleControls,
      TargetPlatform.iOS => cupertinoTextSelectionHandleControls,
      TargetPlatform.macOS => cupertinoDesktopTextSelectionHandleControls,
      TargetPlatform.windows ||
      TargetPlatform.linux => desktopTextSelectionHandleControls,
    };

Widget _platformTextMenu(
  BuildContext context,
  EditableTextState editableTextState,
) => AdaptiveTextSelectionToolbar.editableText(
  editableTextState: editableTextState,
);

class _SettingsTextFieldState extends State<SettingsTextField>
    implements TextSelectionGestureDetectorBuilderDelegate {
  final GlobalKey<EditableTextState> _editableTextKey =
      GlobalKey<EditableTextState>();
  late final TextSelectionGestureDetectorBuilder _gestures =
      TextSelectionGestureDetectorBuilder(delegate: this);
  FocusNode? _ownedFocusNode;
  bool _focused = false;
  bool _hovered = false;
  bool _showSelectionHandles = false;

  @override
  GlobalKey<EditableTextState> get editableTextKey => _editableTextKey;

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => widget.enabled;

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _applyEnabled();
    _focusNode.addListener(_handleFocusChange);
    _focused = _focusNode.hasFocus;
  }

  @override
  void didUpdateWidget(covariant SettingsTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool nodeChanged = oldWidget.focusNode != widget.focusNode;
    if (nodeChanged) {
      final FocusNode previous = oldWidget.focusNode ?? _ownedFocusNode!;
      previous.removeListener(_handleFocusChange);
      _focusNode.addListener(_handleFocusChange);
      _focused = _focusNode.hasFocus;
    }
    if (nodeChanged || oldWidget.enabled != widget.enabled) {
      _applyEnabled();
    }
  }

  void _applyEnabled() {
    final FocusNode node = _focusNode;
    node.canRequestFocus = widget.enabled;
    node.skipTraversal = !widget.enabled;
    if (!widget.enabled && node.hasFocus) {
      node.unfocus();
    }
  }

  void _handleFocusChange() {
    setState(() => _focused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  void _hover(bool hovered) {
    if (hovered != _hovered) {
      setState(() => _hovered = hovered);
    }
  }

  void _handleSelectionChanged(
    TextSelection selection,
    SelectionChangedCause? cause,
  ) {
    final bool show = _shouldShowSelectionHandles(cause);
    if (show != _showSelectionHandles) {
      setState(() => _showSelectionHandles = show);
    }
  }

  bool _shouldShowSelectionHandles(SelectionChangedCause? cause) {
    if (!widget.enabled || !_gestures.shouldShowSelectionHandles) {
      return false;
    }
    return switch (cause) {
      SelectionChangedCause.keyboard => false,
      SelectionChangedCause.longPress ||
      SelectionChangedCause.stylusHandwriting => true,
      SelectionChangedCause.tap ||
      SelectionChangedCause.doubleTap ||
      SelectionChangedCause.forcePress ||
      SelectionChangedCause.drag ||
      SelectionChangedCause.toolbar ||
      null => widget.controller.text.isNotEmpty,
    };
  }

  List<TextInputFormatter> get _formatters => <TextInputFormatter>[
    if (widget.lineBreaksAsSpaces) _lineBreaksToSpaces,
    ...widget.inputFormatters,
  ];

  String? get _semanticsLabel {
    final String? fieldName = widget.semanticLabel ?? widget.hintText;
    final String? prefix = widget.prefixText;
    if (fieldName == null) {
      return prefix;
    }
    return prefix == null ? fieldName : '$fieldName, $prefix';
  }

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final FieldNotesTextStyles textStyles = context.textStyles;
    final Color borderColor = _focused ? Palette.coral : colors.line;
    final TextStyle textStyle = widget.style ?? textStyles.bodySans;
    final String? prefixText = widget.prefixText;
    final Widget editor = Stack(
      alignment: Alignment.centerLeft,
      children: <Widget>[
        if (widget.hintText != null)
          ExcludeSemantics(
            child: IgnorePointer(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: widget.controller,
                builder: (BuildContext context, TextEditingValue value, _) {
                  if (value.text.isNotEmpty) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    widget.hintText!,
                    style: textStyle.copyWith(color: colors.placeholder),
                  );
                },
              ),
            ),
          ),
        EditableText(
          key: _editableTextKey,
          controller: widget.controller,
          focusNode: _focusNode,
          readOnly: !widget.enabled,
          obscureText: widget.obscureText,
          keyboardType: widget.keyboardType ?? TextInputType.text,
          textInputAction: widget.textInputAction,
          textCapitalization: widget.textCapitalization,
          inputFormatters: _formatters,
          maxLines: widget.lineBreaksAsSpaces ? null : 1,
          autocorrect: widget.autocorrect,
          enableSuggestions: widget.enableSuggestions,
          enableIMEPersonalizedLearning: widget.enableIMEPersonalizedLearning,
          style: textStyle,
          cursorColor: colors.accentInk,
          backgroundCursorColor: colors.muted,
          selectionColor: DefaultSelectionStyle.of(context).selectionColor,
          selectionControls: _platformSelectionControls(),
          contextMenuBuilder: _platformTextMenu,
          showSelectionHandles: _showSelectionHandles,
          rendererIgnoresPointer: true,
          onSelectionChanged: _handleSelectionChanged,
          onChanged: widget.onChanged,
          onSubmitted: widget.onSubmitted,
        ),
      ],
    );
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: prefixText == null
          ? editor
          : Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Text(
                    prefixText,
                    style: textStyle.copyWith(color: colors.muted),
                  ),
                ),
                Expanded(child: editor),
              ],
            ),
    );
    final Widget framed = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardBright,
        border: Border.all(color: borderColor, width: Shapes.outlineWidth),
        borderRadius: Shapes.buttonBorderRadius,
      ),
      child: HoverFill(
        hovered: widget.enabled && _hovered,
        borderRadius: Shapes.buttonBorderRadius,
        position: DecorationPosition.background,
        child: content,
      ),
    );
    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.5,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.text : MouseCursor.defer,
        onEnter: (PointerEnterEvent _) => _hover(true),
        onExit: (PointerExitEvent _) => _hover(false),
        child: MergeSemantics(
          child: Semantics(
            label: _semanticsLabel,
            hint: widget.semanticLabel == null ? null : widget.hintText,
            enabled: widget.enabled ? null : false,
            child: widget.enabled
                ? _gestures.buildGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    child: framed,
                  )
                : framed,
          ),
        ),
      ),
    );
  }
}

class SettingsSecretField extends StatelessWidget {
  const SettingsSecretField({
    super.key,
    required this.controller,
    this.hintText,
    this.enabled = true,
    this.onChanged,
    this.semanticLabel,
  });

  final TextEditingController controller;
  final String? hintText;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SettingsTextField(
      controller: controller,
      hintText: hintText,
      enabled: enabled,
      obscureText: true,
      onChanged: onChanged,
      semanticLabel: semanticLabel,
    );
  }
}
