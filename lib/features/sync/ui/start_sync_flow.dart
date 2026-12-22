import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/relay_address.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/features/reminders/reminder_providers.dart';
import 'package:field_notes/features/sync/recovery/recovery_copies.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'invite_code_field.dart';
import 'numbered_words.dart';
import 'recovery_phrase_check.dart';
import 'server_address_field.dart';
import 'sync_flow_page.dart';

const String syncStorageKicker = 'sync & storage';
const String startSyncTitle = 'Start syncing';
const String serverAddressLabel = 'Server address';
const String plainHttpAddressMessage =
    'Use an https:// address. Field Notes only syncs over an encrypted '
    'connection.';
const String inviteCodeLabel = 'Invite code';
const String syncCancelLabel = 'Cancel';
const String syncContinueLabel = 'Continue';
const String recoveryPhraseTitle = 'Your recovery phrase';
const String recoveryPhraseMessage =
    'The only way back in if you lose every device.';
const String saveACopyLabel = 'save a copy';
const String savePictureLabel = 'Picture';
const String saveTextFileLabel = 'Text file';
const String copyPhraseLabel = 'Copy';
const String pictureSavedMessage = 'Picture saved';
const String textFileSavedMessage = 'Text file saved';
const String phraseCopiedMessage = 'Copied for 1 minute';
const String pictureFailedMessage = "The picture couldn't be saved.";
const String textFileFailedMessage = "The text file couldn't be saved.";
const String copyFailedMessage = "The phrase couldn't be copied.";

const String backgroundUploadsTitle = 'Let uploads finish in the background';
const String backgroundUploadsMessage =
    "Your phone may pause apps it thinks you're not using. Set Field Notes' "
    'battery to Unrestricted so videos keep uploading after you close the app.';
const String notNowLabel = 'Not now';
const String openBatterySettingsLabel = 'Open battery settings';

const Key startSyncContinueKey = ValueKey<String>('start-sync-continue');
const Key recoveryContinueKey = ValueKey<String>(
  'start-sync-recovery-continue',
);
const Key savePictureKey = ValueKey<String>('recovery-save-picture');
const Key saveTextFileKey = ValueKey<String>('recovery-save-text');
const Key copyPhraseKey = ValueKey<String>('recovery-copy');
const Key recoveryCopyStatusKey = ValueKey<String>('recovery-copy-status');

Key recoveryWordKey(int position) =>
    ValueKey<String>('recovery-word-$position');

const String _flowBarrierLabel = 'Dismiss';
const Duration _flowFade = Duration(milliseconds: 150);
const double _flowGap = 16;
const double _labelGap = 6;
const int _wordColumnsWide = 3;
const int _wordColumnsPhone = 2;
const double _copyGap = 8;
const double _copyStatusGap = 10;
const double _panelRadius = 16;
const double _flowButtonBorderWidth = 1.5;
const double _fieldRingGap = 2;
const FocusRingSurface _fieldRingSurface = FocusRingSurface.light;
const EdgeInsets _panelPadding = EdgeInsets.fromLTRB(16, 16, 16, 18);

bool syncFlowUsesSheet(BuildContext context) =>
    resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar;

bool syncFlowOnAndroid(BuildContext context) =>
    Theme.of(context).platform == TargetPlatform.android;

TextStyle syncFlowHintStyle(BuildContext context) =>
    context.textStyles.captionSans.copyWith(color: context.colors.muted);

Uri? _typedServerAddress(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) {
    return null;
  }
  return Uri.tryParse(trimmed.contains('://') ? trimmed : 'https://$trimmed');
}

Uri? parseServerAddress(String input) {
  final Uri? parsed = _typedServerAddress(input);
  if (parsed == null || !isUsableRelayAddress(parsed)) {
    return null;
  }
  return parsed;
}

String serverAddressRefusal(String input) {
  final Uri? parsed = _typedServerAddress(input);
  return parsed != null && isPlainHttpRelayAddress(parsed)
      ? plainHttpAddressMessage
      : unreachableMessage;
}

Future<T?> showSyncFlow<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final bool sheet = syncFlowUsesSheet(context);
  final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: _flowBarrierLabel,
    barrierColor: Colors.transparent,
    transitionDuration: still
        ? Duration.zero
        : sheet
        ? phoneSheetEntrance
        : _flowFade,
    pageBuilder:
        (
          BuildContext flowContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return DialogHost(child: Builder(builder: builder));
        },
    transitionBuilder:
        (
          BuildContext flowContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          if (sheet) {
            return child;
          }
          return FadeTransition(
            opacity: animation.drive(CurveTween(curve: Curves.easeOut)),
            child: child,
          );
        },
  );
}

final Animatable<Offset> _flowRise = Tween<Offset>(
  begin: const Offset(0, 1),
  end: Offset.zero,
).chain(CurveTween(curve: phoneSheetCurve));

class SyncFlowSlide extends StatelessWidget {
  const SyncFlowSlide({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Animation<double> route =
        ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    return SlideTransition(position: route.drive(_flowRise), child: child);
  }
}

Future<void> startSync(BuildContext context, WidgetRef ref) async {
  final bool? started = await showSyncFlow<bool>(
    context,
    builder: (BuildContext flowContext) => const StartSyncFlow(),
  );
  if (started == true && context.mounted) {
    await afterSyncTurnedOn(context, ref);
  }
}

Future<void> afterSyncTurnedOn(BuildContext context, WidgetRef ref) async {
  if (!syncFlowOnAndroid(context)) {
    return;
  }
  await ref
      .read(reminderPermissionStatusProvider.notifier)
      .requestUnlessGranted();
  if (!context.mounted) {
    return;
  }
  final bool exempt;
  try {
    exempt = await ref.read(batterySettingsProvider).isExempt();
  } on Exception catch (error) {
    debugPrint('Battery state check failed: $error');
    return;
  }
  if (exempt || !context.mounted) {
    return;
  }
  await showBackgroundUploadsSheet(context, ref);
}

Future<void> showBackgroundUploadsSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final bool open = await showConfirmDialog(
    context,
    title: backgroundUploadsTitle,
    message: backgroundUploadsMessage,
    confirmLabel: openBatterySettingsLabel,
    cancelLabel: notNowLabel,
  );
  if (open) {
    await openBatterySettings(ref);
  }
}

Future<void> openBatterySettings(WidgetRef ref) async {
  try {
    await ref.read(batterySettingsProvider).open();
  } on Exception catch (error) {
    debugPrint('Battery settings failed to open: $error');
  }
  ref.invalidate(batteryExemptProvider);
}

class SyncFlowAction {
  const SyncFlowAction({
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.danger = false,
    this.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final Key? key;
}

class SyncFlowFrame extends StatelessWidget {
  const SyncFlowFrame({
    super.key,
    required this.title,
    this.message,
    this.content = const <Widget>[],
    required this.actions,
  });

  final String title;
  final String? message;
  final List<Widget> content;
  final List<SyncFlowAction> actions;

  @override
  Widget build(BuildContext context) {
    final (SyncFlowAction? safe, SyncFlowAction? action) = _safeAndAction(
      actions,
    );
    final Widget frame = ConfirmFrame(
      title: title,
      message: message,
      safe: safe == null ? null : _choice(safe),
      action: action == null ? null : _choice(action),
      children: <Widget>[
        for (final Widget child in content) ...<Widget>[
          const SizedBox(height: _flowGap),
          child,
        ],
      ],
    );
    if (syncFlowUsesSheet(context)) {
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: FadeTransition(
              opacity:
                  ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation,
              child: const _SyncFlowScrim(color: phoneSheetBarrierColor),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SyncFlowSlide(child: frame),
          ),
        ],
      );
    }
    return Stack(
      children: <Widget>[
        Positioned.fill(child: _SyncFlowScrim(color: confirmDimming())),
        SafeArea(
          child: Material(type: MaterialType.transparency, child: frame),
        ),
      ],
    );
  }
}

bool _emphasised(SyncFlowAction action) => action.primary || action.danger;

(SyncFlowAction?, SyncFlowAction?) _safeAndAction(
  List<SyncFlowAction> actions,
) => switch (actions) {
  [] => (null, null),
  [final SyncFlowAction only] =>
    _emphasised(only) ? (null, only) : (only, null),
  [final SyncFlowAction first, final SyncFlowAction second] =>
    _emphasised(first) && !_emphasised(second)
        ? (second, first)
        : (first, second),
  _ => throw ArgumentError.value(
    actions.length,
    'actions',
    'A sync pop-up offers at most two answers',
  ),
};

ConfirmFrameChoice _choice(SyncFlowAction action) => ConfirmFrameChoice(
  key: action.key,
  label: action.label,
  danger: action.danger,
  onPressed: action.onPressed,
);

class _SyncFlowScrim extends StatelessWidget {
  const _SyncFlowScrim({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () => Navigator.maybePop(context),
      child: ColoredBox(color: color),
    );
  }
}

class SyncFlowButton extends StatelessWidget {
  const SyncFlowButton({super.key, required this.action});

  final SyncFlowAction action;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final VoidCallback? onPressed = action.onPressed;
    if (action.danger) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: phoneSheetButtonHeight),
        child: StickerButton(
          key: action.key,
          label: action.label,
          onPressed: onPressed,
          variant: StickerButtonVariant.danger,
          borderRadius: phoneSheetButtonRadius,
          labelStyle: phoneSheetButtonStyle,
        ),
      );
    }
    final bool emphasis = action.primary;
    final Color background = emphasis ? Palette.coral : colors.cardLight;
    return Pressable(
      key: action.key,
      label: action.label,
      onPressed: onPressed,
      borderRadius: phoneSheetButtonRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: SizedBox(
          height: phoneSheetButtonHeight,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              border: Border.all(
                color: colors.line,
                width: _flowButtonBorderWidth,
              ),
              borderRadius: phoneSheetButtonRadius,
              boxShadow: emphasis ? context.shadows.emphasis : null,
            ),
            child: HoverFill(
              hovered: hovered,
              surface: emphasis
                  ? FocusRingSurface.dark
                  : FocusRingSurface.light,
              borderRadius: phoneSheetButtonRadius,
              position: DecorationPosition.background,
              child: Center(
                child: Text(
                  action.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: phoneSheetButtonStyle.copyWith(
                    color: emphasis ? Palette.onAccent : colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SyncFlowField extends StatefulWidget {
  const SyncFlowField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.keyboardType,
    this.enabled = true,
    this.onChanged,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.enableIMEPersonalizedLearning = true,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final TextInputType? keyboardType;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final bool autocorrect;
  final bool enableSuggestions;
  final bool enableIMEPersonalizedLearning;

  @override
  State<SyncFlowField> createState() => _SyncFlowFieldState();
}

class _SyncFlowFieldState extends State<SyncFlowField> {
  late final FocusNode _focus = FocusNode(debugLabel: widget.label)
    ..addListener(_onFocusChange);

  void _onFocusChange() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double reach = _fieldRingGap + _fieldRingSurface.width;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(widget.label, style: context.textStyles.labelSans),
        ),
        const SizedBox(height: _labelGap),
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: phoneSheetButtonHeight,
              ),
              child: SettingsTextField(
                controller: widget.controller,
                focusNode: _focus,
                hintText: widget.hintText,
                keyboardType: widget.keyboardType,
                enabled: widget.enabled,
                onChanged: widget.onChanged,
                semanticLabel: widget.label,
                autocorrect: widget.autocorrect,
                enableSuggestions: widget.enableSuggestions,
                enableIMEPersonalizedLearning:
                    widget.enableIMEPersonalizedLearning,
              ),
            ),
            if (_focus.hasFocus)
              Positioned(
                left: -reach,
                top: -reach,
                right: -reach,
                bottom: -reach,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: _fieldRingSurface.colorIn(context.colors),
                        width: _fieldRingSurface.width,
                      ),
                      borderRadius:
                          Shapes.buttonBorderRadius +
                          BorderRadius.all(Radius.circular(reach)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class SyncFlowError extends StatelessWidget {
  const SyncFlowError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: context.textStyles.bodySans.copyWith(
          color: context.colors.dangerInk,
        ),
      ),
    );
  }
}

enum _StartStage { address, phrase, check }

enum _RecoveryCopyKind { picture, textFile, clipboard }

final class _CopyStatus {
  const _CopyStatus(this.message, {required this.failed});

  factory _CopyStatus.of(_RecoveryCopyKind kind, RecoveryCopyOutcome outcome) =>
      switch ((kind, outcome)) {
        (_RecoveryCopyKind.picture, RecoveryCopyOutcome.saved) =>
          const _CopyStatus(pictureSavedMessage, failed: false),
        (_RecoveryCopyKind.textFile, RecoveryCopyOutcome.saved) =>
          const _CopyStatus(textFileSavedMessage, failed: false),
        (_RecoveryCopyKind.clipboard, RecoveryCopyOutcome.saved) =>
          const _CopyStatus(phraseCopiedMessage, failed: false),
        (_RecoveryCopyKind.picture, RecoveryCopyOutcome.failed) =>
          const _CopyStatus(pictureFailedMessage, failed: true),
        (_RecoveryCopyKind.textFile, RecoveryCopyOutcome.failed) =>
          const _CopyStatus(textFileFailedMessage, failed: true),
        (_RecoveryCopyKind.clipboard, RecoveryCopyOutcome.failed) =>
          const _CopyStatus(copyFailedMessage, failed: true),
        (_, RecoveryCopyOutcome.dismissed) => throw ArgumentError.value(
          outcome,
          'outcome',
          'A closed save dialog leaves the status as it was',
        ),
      };

  final String message;
  final bool failed;
}

class StartSyncFlow extends ConsumerStatefulWidget {
  const StartSyncFlow({super.key});

  @override
  ConsumerState<StartSyncFlow> createState() => _StartSyncFlowState();
}

class _StartSyncFlowState extends ConsumerState<StartSyncFlow> {
  final TextEditingController _address = TextEditingController();
  final TextEditingController _invite = TextEditingController();
  _StartStage _stage = _StartStage.address;
  PendingEnrolment? _pending;
  Uri? _server;
  String? _error;
  bool _busy = false;
  bool _phraseSaved = false;
  _CopyStatus? _copyStatus;

  @override
  void initState() {
    super.initState();
    _address.addListener(_fieldsChanged);
    _invite.addListener(_fieldsChanged);
  }

  @override
  void dispose() {
    _address
      ..removeListener(_fieldsChanged)
      ..dispose();
    _invite
      ..removeListener(_fieldsChanged)
      ..dispose();
    super.dispose();
  }

  void _fieldsChanged() => setState(() {});

  bool get _readyToContinue =>
      _address.text.trim().isNotEmpty && isCompleteInviteCode(_invite.text);

  Future<void> _continue() async {
    if (_busy || !_readyToContinue) {
      return;
    }
    final Uri? address = readServerAddress(_address.text);
    if (address == null) {
      setState(
        () => _error = serverAddressRefusal(
          '$serverAddressPrefix${_address.text}',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final PendingEnrolment pending = await ref
          .read(enrolmentServiceProvider)
          .start(relayUrl: address, inviteCode: _invite.text);
      if (!mounted) {
        return;
      }
      setState(() {
        _pending = pending;
        _server = address;
        _stage = _StartStage.phrase;
      });
    } on SyncSetupException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _saveCopy(
    PendingEnrolment pending,
    _RecoveryCopyKind kind,
  ) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    final RecoveryCopies copies = ref.read(recoveryCopiesProvider);
    final String server = '${_server ?? ''}';
    final RecoveryCopyOutcome outcome = switch (kind) {
      _RecoveryCopyKind.picture => await copies.savePicture(
        words: pending.words,
        server: server,
      ),
      _RecoveryCopyKind.textFile => await copies.saveText(
        words: pending.words,
        server: server,
      ),
      _RecoveryCopyKind.clipboard => await copies.copy(words: pending.words),
    };
    if (!mounted) {
      return;
    }
    final _CopyStatus? status = outcome == RecoveryCopyOutcome.dismissed
        ? _copyStatus
        : _CopyStatus.of(kind, outcome);
    setState(() {
      _busy = false;
      _phraseSaved = _phraseSaved || outcome == RecoveryCopyOutcome.saved;
      _copyStatus = status;
    });
    if (status != null && outcome != RecoveryCopyOutcome.dismissed) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        status.message,
        Directionality.of(context),
      );
    }
  }

  Future<void> _continueFromPhrase(PendingEnrolment pending) async {
    if (_busy) {
      return;
    }
    if (!_phraseSaved) {
      setState(() => _stage = _StartStage.check);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await pending.confirmSaved();
      if (mounted) {
        _close(true);
      }
    } on Exception catch (error) {
      debugPrint('Turning sync on after a saved copy failed: $error');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = setupFailedMessage;
        });
      }
    }
  }

  void _close(bool started) => Navigator.of(context).pop(started);

  @override
  Widget build(BuildContext context) {
    final PendingEnrolment? pending = _pending;
    final bool closable = _stage == _StartStage.address;
    return PopScope<bool>(
      canPop: closable,
      child: KeyedSubtree(
        key: ValueKey<_StartStage>(_stage),
        child: switch (_stage) {
          _StartStage.address => _addressStage(closable: closable),
          _StartStage.phrase when pending != null => _phraseStage(
            pending,
            closable: closable,
          ),
          _StartStage.check when pending != null => RecoveryPhraseCheck(
            enrolment: pending,
            closable: closable,
            onBack: () => setState(() => _stage = _StartStage.phrase),
            onConfirmed: () => _close(true),
          ),
          _ => _addressStage(closable: closable),
        },
      ),
    );
  }

  Widget _addressStage({required bool closable}) {
    final String? error = _error;
    return SyncTaskFrame(
      kicker: syncStorageKicker,
      title: startSyncTitle,
      closable: closable,
      content: <Widget>[
        SyncFlowPanel(
          children: <Widget>[
            SyncFieldLabel(
              label: serverAddressLabel,
              child: ServerAddressField(controller: _address, enabled: !_busy),
            ),
            SyncFieldLabel(
              label: inviteCodeLabel,
              child: InviteCodeField(controller: _invite, enabled: !_busy),
            ),
          ],
        ),
        if (error != null) SyncFlowError(message: error),
      ],
      actions: <SyncFlowAction>[
        SyncFlowAction(
          label: syncCancelLabel,
          onPressed: _busy ? null : () => _close(false),
        ),
        SyncFlowAction(
          key: startSyncContinueKey,
          label: syncContinueLabel,
          primary: true,
          onPressed: _busy || !_readyToContinue ? null : _continue,
        ),
      ],
    );
  }

  Widget _phraseStage(PendingEnrolment pending, {required bool closable}) {
    final _CopyStatus? status = _copyStatus;
    final String? error = _error;
    return SyncTaskFrame(
      kicker: syncStorageKicker,
      title: recoveryPhraseTitle,
      message: recoveryPhraseMessage,
      closable: closable,
      content: <Widget>[
        SyncFlowPanel(
          children: <Widget>[RecoveryWordGrid(words: pending.words)],
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(saveACopyLabel, style: context.textStyles.sectionHeaderAccent),
            const SizedBox(height: _labelGap),
            Row(
              children: <Widget>[
                for (final (Key key, String label, _RecoveryCopyKind kind)
                    in const <(Key, String, _RecoveryCopyKind)>[
                      (
                        savePictureKey,
                        savePictureLabel,
                        _RecoveryCopyKind.picture,
                      ),
                      (
                        saveTextFileKey,
                        saveTextFileLabel,
                        _RecoveryCopyKind.textFile,
                      ),
                      (
                        copyPhraseKey,
                        copyPhraseLabel,
                        _RecoveryCopyKind.clipboard,
                      ),
                    ]) ...<Widget>[
                  if (kind != _RecoveryCopyKind.picture)
                    const SizedBox(width: _copyGap),
                  Expanded(
                    child: SyncFlowButton(
                      action: SyncFlowAction(
                        key: key,
                        label: label,
                        onPressed: _busy
                            ? null
                            : () => _saveCopy(pending, kind),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (status != null) ...<Widget>[
              const SizedBox(height: _copyStatusGap),
              Semantics(
                liveRegion: true,
                child: Text(
                  status.message,
                  key: recoveryCopyStatusKey,
                  style: context.textStyles.labelSans.copyWith(
                    color: status.failed
                        ? context.colors.dangerInk
                        : context.colors.mutedDeep,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (error != null) SyncFlowError(message: error),
      ],
      actions: <SyncFlowAction>[
        SyncFlowAction(
          key: recoveryContinueKey,
          label: syncContinueLabel,
          primary: true,
          onPressed: _busy ? null : () => _continueFromPhrase(pending),
        ),
      ],
    );
  }
}

class SyncFieldLabel extends StatelessWidget {
  const SyncFieldLabel({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(label, style: context.textStyles.labelSans),
        ),
        const SizedBox(height: _labelGap),
        child,
      ],
    );
  }
}

class SyncFlowPanel extends StatelessWidget {
  const SyncFlowPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardLight,
        border: Border.all(color: colors.line, width: Shapes.outlineWidth),
        borderRadius: const BorderRadius.all(Radius.circular(_panelRadius)),
      ),
      child: Padding(
        padding: _panelPadding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (int index = 0; index < children.length; index++) ...<Widget>[
              if (index > 0) const SizedBox(height: _flowGap),
              children[index],
            ],
          ],
        ),
      ),
    );
  }
}

int recoveryWordColumns(BuildContext context) =>
    syncFlowUsesSheet(context) ? _wordColumnsPhone : _wordColumnsWide;

class RecoveryWordGrid extends StatelessWidget {
  const RecoveryWordGrid({super.key, required this.words});

  final List<String> words;

  @override
  Widget build(BuildContext context) {
    return NumberedColumns(
      columns: recoveryWordColumns(context),
      children: <Widget>[
        for (int index = 0; index < words.length; index++)
          NumberedWordTile(
            key: recoveryWordKey(index + 1),
            position: index + 1,
            word: words[index],
          ),
      ],
    );
  }
}
