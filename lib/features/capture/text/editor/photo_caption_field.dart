import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/note_engine/layout/note_typography.dart'
    show NoteTypography;

const Key photoCaptionFieldEditorKey = ValueKey<String>('photo-caption-editor');

const String photoCaptionFieldHint = 'Caption';

const double photoCaptionFieldTarget = 48;

final RegExp _forbidden = RegExp(r'[\]\r\n]');

final StrutStyle _captionStrut = StrutStyle.fromTextStyle(
  NoteTypography.caption,
  forceStrutHeight: true,
);

double photoCaptionLineHeight(TextScaler scaler) {
  final TextPainter painter = TextPainter(
    text: const TextSpan(text: 'Ag', style: NoteTypography.caption),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  final double height = painter.height;
  painter.dispose();
  return height;
}

EdgeInsets photoCaptionFieldReach({
  required double lineHeight,
  required double roomAbove,
}) {
  final double spare = math.max(0, photoCaptionFieldTarget - lineHeight);
  final double above = math.min(roomAbove, spare / 2);
  return EdgeInsets.only(top: above, bottom: spare - above);
}

class PhotoCaptionField extends StatefulWidget {
  const PhotoCaptionField({
    super.key,
    required this.caption,
    required this.width,
    required this.height,
    required this.onCommit,
    required this.onCancel,
    this.reach = EdgeInsets.zero,
    this.focusNode,
  });

  final String caption;
  final double width;
  final double height;
  final ValueChanged<String> onCommit;
  final VoidCallback onCancel;
  final EdgeInsets reach;
  final FocusNode? focusNode;

  @override
  State<PhotoCaptionField> createState() => _PhotoCaptionFieldState();
}

class _PhotoCaptionFieldState extends State<PhotoCaptionField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.caption)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.caption.length,
        );
  late final FocusNode? _ownFocus = widget.focusNode == null
      ? FocusNode(debugLabel: photoCaptionFieldHint)
      : null;
  bool _settled = false;

  FocusNode get _focus => widget.focusNode ?? _ownFocus!;

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _controller.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  void _commit() {
    if (_settled) {
      return;
    }
    _settled = true;
    widget.onCommit(_controller.text);
  }

  void _cancel() {
    if (_settled) {
      return;
    }
    _settled = true;
    widget.onCancel();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _cancel();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _commit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      onTapOutside: (PointerDownEvent event) => _commit(),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: Semantics(
          container: true,
          child: SizedBox(
            width: widget.width,
            height: widget.height + widget.reach.vertical,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _focus.requestFocus,
                  ),
                ),
                Padding(
                  padding: widget.reach,
                  child: SizedBox(
                    width: widget.width,
                    height: widget.height,
                    child: _field(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field() {
    final FieldNotesTextStyles textStyles = context.textStyles;
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        label: photoCaptionFieldHint,
        child: TextField(
          key: photoCaptionFieldEditorKey,
          controller: _controller,
          focusNode: _focus,
          maxLines: 1,
          style: textStyles.captionSans,
          strutStyle: _captionStrut,
          textAlign: TextAlign.center,
          cursorColor: context.colors.accentInk,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.deny(_forbidden),
          ],
          onSubmitted: (String _) => _commit(),
          decoration: InputDecoration.collapsed(
            hintText: null,
            hint: ExcludeSemantics(
              child: Text(
                photoCaptionFieldHint,
                style: Theme.of(context).textTheme.bodyLarge!.merge(
                  textStyles.captionSans.copyWith(
                    color: context.colors.placeholder,
                  ),
                ),
                strutStyle: _captionStrut,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
