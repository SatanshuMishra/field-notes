import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';
import '../widgets/phone_sheet.dart';
import '../widgets/sticker_button.dart';
import '../widgets/sticker_card.dart';
import 'dialog_host.dart';

const Key confirmDialogConfirmKey = ValueKey<String>('confirm-dialog-confirm');
const Key confirmDialogCancelKey = ValueKey<String>('confirm-dialog-cancel');

const double confirmDialogWidth = 440;
const double confirmWindowGutter = 16;
const double confirmDialogPadding = 24;
const double confirmMessageGap = 8;
const double confirmActionsGap = 22;
const double confirmActionSpacing = 10;
const double confirmDimmingAlpha = 0.42;
const double _unavailableOpacity = 0.45;

const EdgeInsets confirmSheetBodyPadding = EdgeInsets.fromLTRB(20, 10, 20, 4);
const EdgeInsets confirmSheetFooterPadding = EdgeInsets.fromLTRB(
  12,
  14,
  12,
  12,
);

const double phoneSheetButtonHeight = 48;
const BorderRadius phoneSheetButtonRadius = BorderRadius.all(
  Radius.circular(14),
);
const double _phoneSheetButtonBorderWidth = 1.5;
const EdgeInsets _phoneSheetButtonPadding = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 8,
);
const double _lightForegroundLuminance = 0.5;

const TextStyle confirmMessageStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 15,
  fontWeight: FontWeight.w400,
  height: 1.5,
);

const TextStyle _choiceLabelStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 13.5,
  fontWeight: FontWeight.w600,
  height: 1,
);

const TextStyle phoneSheetButtonStyle = TextStyle(
  fontFamily: TypographyTokens.sans,
  fontSize: 14,
  fontWeight: FontWeight.w600,
);

Color confirmDimming() =>
    Palette.toolbarInk.withValues(alpha: confirmDimmingAlpha);

bool usesConfirmSheet(BuildContext context) =>
    resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar;

Future<T?> showConfirmFrame<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => usesConfirmSheet(context)
    ? showPhoneSheet<T>(context, builder: builder)
    : showDialog<T>(
        context: context,
        barrierDismissible: true,
        barrierColor: confirmDimming(),
        builder: (BuildContext dialogContext) =>
            DialogHost(child: Builder(builder: builder)),
      );

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  required String cancelLabel,
  bool danger = false,
  Key confirmKey = confirmDialogConfirmKey,
  Key cancelKey = confirmDialogCancelKey,
}) async {
  final _ConfirmContent content = _ConfirmContent(
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    danger: danger,
    confirmKey: confirmKey,
    cancelKey: cancelKey,
  );
  final bool? confirmed = await showConfirmFrame<bool>(
    context,
    builder: (BuildContext _) => _ResolvingConfirm(content: content),
  );
  return confirmed ?? false;
}

@immutable
final class ConfirmFrameChoice {
  const ConfirmFrameChoice({
    required this.label,
    required this.onPressed,
    this.key,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? key;
  final bool danger;
}

class ConfirmFrame extends StatelessWidget {
  const ConfirmFrame({
    super.key,
    required this.title,
    required this.safe,
    this.message,
    this.children = const <Widget>[],
    this.action,
  });

  final String title;
  final String? message;
  final List<Widget> children;
  final ConfirmFrameChoice? safe;
  final ConfirmFrameChoice? action;

  @override
  Widget build(BuildContext context) {
    final Widget words = _ConfirmWords(
      title: title,
      message: message,
      children: children,
    );
    return usesConfirmSheet(context)
        ? _ConfirmSheetFrame(words: words, safe: safe, action: action)
        : _ConfirmCardFrame(words: words, safe: safe, action: action);
  }
}

@immutable
class _ConfirmContent {
  const _ConfirmContent({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.danger,
    required this.confirmKey,
    required this.cancelKey,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool danger;
  final Key confirmKey;
  final Key cancelKey;
}

List<Widget> _choicesInOrder(
  TargetPlatform platform, {
  required Widget? safe,
  required Widget? action,
}) => switch ((safe, action)) {
  (final Widget safe?, final Widget action?) => confirmChoicesInOrder(
    platform,
    safe: safe,
    action: action,
  ),
  (final Widget safe?, null) => <Widget>[safe],
  (null, final Widget action?) => <Widget>[action],
  (null, null) => const <Widget>[],
};

List<Widget> confirmChoicesInOrder(
  TargetPlatform platform, {
  required Widget safe,
  required Widget action,
}) {
  final bool actionLeads =
      platform == TargetPlatform.windows ||
      resolveShellLayout(platform) == ShellLayout.bottomBar;
  return actionLeads ? <Widget>[action, safe] : <Widget>[safe, action];
}

class ConfirmChoiceButton extends StatelessWidget {
  const ConfirmChoiceButton.safe({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.ground = StickerGround.page,
  }) : danger = false,
       takesFocus = true;

  const ConfirmChoiceButton.action({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.ground = StickerGround.page,
    this.danger = true,
  }) : takesFocus = false;

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final StickerGround ground;
  final bool danger;
  final bool takesFocus;

  StickerButtonVariant get _variant => switch ((takesFocus, danger, ground)) {
    (true, _, StickerGround.page) => StickerButtonVariant.secondary,
    (true, _, StickerGround.media) => StickerButtonVariant.stageSoft,
    (false, true, _) => StickerButtonVariant.danger,
    (false, false, _) => StickerButtonVariant.primary,
  };

  @override
  Widget build(BuildContext context) {
    return MinTarget.button(
      child: StickerButton(
        key: buttonKey,
        label: label,
        variant: _variant,
        ground: ground,
        focusSurface: switch (ground) {
          StickerGround.page => FocusRingSurface.light,
          StickerGround.media => FocusRingSurface.dark,
        },
        labelStyle: _choiceLabelStyle,
        autofocus: takesFocus,
        onPressed: onPressed,
      ),
    );
  }
}

class _ConfirmWords extends StatelessWidget {
  const _ConfirmWords({
    required this.title,
    required this.message,
    required this.children,
  });

  final String title;
  final String? message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final String? message = this.message;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(title, style: context.textStyles.title),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: confirmMessageGap),
          Text(
            message,
            style: confirmMessageStyle.copyWith(color: context.colors.inkSoft),
          ),
        ],
        ...children,
      ],
    );
  }
}

mixin _ResolvesOnce<T extends StatefulWidget> on State<T> {
  bool _resolved = false;

  void resolve(bool result) {
    if (_resolved) {
      return;
    }
    _resolved = true;
    Navigator.of(context).pop(result);
  }
}

class _ResolvingConfirm extends StatefulWidget {
  const _ResolvingConfirm({required this.content});

  final _ConfirmContent content;

  @override
  State<_ResolvingConfirm> createState() => _ResolvingConfirmState();
}

class _ResolvingConfirmState extends State<_ResolvingConfirm>
    with _ResolvesOnce<_ResolvingConfirm> {
  @override
  Widget build(BuildContext context) {
    final _ConfirmContent content = widget.content;
    return ConfirmFrame(
      title: content.title,
      message: content.message,
      safe: ConfirmFrameChoice(
        key: content.cancelKey,
        label: content.cancelLabel,
        onPressed: () => resolve(false),
      ),
      action: ConfirmFrameChoice(
        key: content.confirmKey,
        label: content.confirmLabel,
        danger: content.danger,
        onPressed: () => resolve(true),
      ),
    );
  }
}

class _ConfirmSheetFrame extends StatelessWidget {
  const _ConfirmSheetFrame({
    required this.words,
    required this.safe,
    required this.action,
  });

  final Widget words;
  final ConfirmFrameChoice? safe;
  final ConfirmFrameChoice? action;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final ConfirmFrameChoice? safe = this.safe;
    final ConfirmFrameChoice? action = this.action;
    return PhoneSheet(
      footerDirection: Axis.vertical,
      footerPadding: confirmSheetFooterPadding,
      actions: _choicesInOrder(
        Theme.of(context).platform,
        safe: safe == null
            ? null
            : PhoneSheetButton(
                key: safe.key,
                label: safe.label,
                background: colors.cardLight,
                foreground: colors.ink,
                autofocus: true,
                onPressed: safe.onPressed,
              ),
        action: action == null ? null : _sheetAction(context, action),
      ),
      child: Padding(padding: confirmSheetBodyPadding, child: words),
    );
  }

  Widget _sheetAction(BuildContext context, ConfirmFrameChoice action) =>
      action.danger
      ? ConstrainedBox(
          constraints: const BoxConstraints(minHeight: phoneSheetButtonHeight),
          child: StickerButton(
            key: action.key,
            label: action.label,
            variant: StickerButtonVariant.danger,
            labelStyle: phoneSheetButtonStyle,
            borderRadius: phoneSheetButtonRadius,
            onPressed: action.onPressed,
          ),
        )
      : PhoneSheetButton(
          key: action.key,
          label: action.label,
          background: Palette.coral,
          foreground: Palette.onAccent,
          shadows: context.shadows.emphasis,
          onPressed: action.onPressed,
        );
}

class PhoneSheetButton extends StatelessWidget {
  const PhoneSheetButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.shadows,
    this.autofocus = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;
  final List<BoxShadow>? shadows;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final Widget button = Pressable(
      label: label,
      onPressed: onPressed,
      autofocus: autofocus,
      borderRadius: phoneSheetButtonRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: phoneSheetButtonHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            border: Border.all(
              color: context.colors.line,
              width: _phoneSheetButtonBorderWidth,
            ),
            borderRadius: phoneSheetButtonRadius,
            boxShadow: shadows,
          ),
          child: _HoverVeil(
            hovered: hovered,
            foreground: foreground,
            borderRadius: phoneSheetButtonRadius,
            child: Center(
              child: Padding(
                padding: _phoneSheetButtonPadding,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: phoneSheetButtonStyle.copyWith(color: foreground),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return onPressed == null
        ? Opacity(opacity: _unavailableOpacity, child: button)
        : button;
  }
}

class _HoverVeil extends StatelessWidget {
  const _HoverVeil({
    required this.hovered,
    required this.foreground,
    required this.borderRadius,
    required this.child,
  });

  final bool hovered;
  final Color foreground;
  final BorderRadius borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final FocusRingSurface surface =
        foreground.computeLuminance() > _lightForegroundLuminance
        ? FocusRingSurface.dark
        : FocusRingSurface.light;
    return HoverFill(
      hovered: hovered,
      surface: surface,
      borderRadius: borderRadius,
      position: DecorationPosition.background,
      child: child,
    );
  }
}

class _ConfirmCardFrame extends StatelessWidget {
  const _ConfirmCardFrame({
    required this.words,
    required this.safe,
    required this.action,
  });

  final Widget words;
  final ConfirmFrameChoice? safe;
  final ConfirmFrameChoice? action;

  @override
  Widget build(BuildContext context) {
    final ConfirmFrameChoice? safe = this.safe;
    final ConfirmFrameChoice? action = this.action;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: confirmWindowGutter),
        child: SizedBox(
          width: confirmDialogWidth,
          child: StickerCard(
            surface: context.colors.cardBright,
            padding: const EdgeInsets.all(confirmDialogPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Flexible(child: SingleChildScrollView(child: words)),
                const SizedBox(height: confirmActionsGap),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: confirmActionSpacing,
                  runSpacing: confirmActionSpacing,
                  children: _choicesInOrder(
                    Theme.of(context).platform,
                    safe: safe == null
                        ? null
                        : ConfirmChoiceButton.safe(
                            buttonKey: safe.key,
                            label: safe.label,
                            onPressed: safe.onPressed,
                          ),
                    action: action == null
                        ? null
                        : ConfirmChoiceButton.action(
                            buttonKey: action.key,
                            label: action.label,
                            danger: action.danger,
                            onPressed: action.onPressed,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
