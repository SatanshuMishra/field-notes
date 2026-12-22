import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/settings_fields/settings_text_field.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_gate.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../journal_data_controller.dart';
import '../settings_data_controller.dart';
import '../settings_providers.dart';

const String keepJournalLabel = 'Keep my journal';
const String syncDeleteTitle = 'Reset Field Notes';
const String removeFromThisDeviceMessage =
    'Your server and other devices keep the journal.';
const String everywhereLabel = 'Everywhere';
const String everywhereChoiceMessage =
    'Deletes it from your server and all your devices.';
const String deleteJournalEverywhereLabel = 'Delete everywhere';
const String resetEraseMessage = "You can't undo it.";
const String unsyncedChangesLostMessage =
    "Changes that haven't synced yet will be lost.";
const String onlyDeviceMessage =
    'Your server keeps the journal. You need your recovery phrase to get it '
    'back.';
const String maybeOnlyDeviceMessage =
    'If this is your only device, you need your recovery phrase to get the '
    'journal back.';
const String deleteEverywhereTitle = 'Delete from everywhere?';
const String erasedFromLabel = 'Your journal is erased from:';
const String yourServerLabel = 'Your server';
const String recoveryWontHelpMessage =
    "Your recovery phrase won't bring it back.";
const String continueLabel = 'Continue';
const String lastCheckTitle = 'Last check';
const String lastCheckMessage = 'This deletes your journal for good.';
const String deleteWord = 'delete';
const String deleteEverywhereWords = 'delete everywhere';

const Key removeFromThisDeviceKey = ValueKey<String>('sync-delete-remove');
const Key deleteEverywhereKey = ValueKey<String>('sync-delete-everywhere');
const Key resetConfirmKey = ValueKey<String>('reset-confirm');
const Key resetKeepKey = ValueKey<String>('reset-keep');
const Key resetWordFieldKey = ValueKey<String>('reset-word-field');

const int _devicesStillLoading = -1;
const double _choiceGap = 10;
const double _sectionGap = 14;
const double _lineGap = 6;
const double _fieldLabelGap = 6;
const double _choiceRadius = 14;
const double _choiceMinHeight = 56;
const double _bulletSize = 5;
const double _bulletGap = 10;
const EdgeInsets _choicePadding = EdgeInsets.symmetric(
  horizontal: 16,
  vertical: 12,
);

String thisDeviceName(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => 'phone',
  TargetPlatform.windows => 'PC',
  TargetPlatform.macOS => 'Mac',
  TargetPlatform.linux => 'computer',
};

String thisDeviceChoiceLabel(TargetPlatform platform) =>
    'This ${thisDeviceName(platform)}';

String resetThisDeviceTitle(TargetPlatform platform) =>
    'Reset this ${thisDeviceName(platform)}?';

String resetThisDeviceMessage(TargetPlatform platform) =>
    'Every entry, photo and setting on this ${thisDeviceName(platform)} is '
    "erased. $resetEraseMessage";

String resetThisDeviceAction(TargetPlatform platform) =>
    'Reset this ${thisDeviceName(platform)}';

String typeToConfirmLabel(String words) => 'Type "$words" to confirm';

String resetUnderWayLabel(ResetChoice choice) => switch (choice) {
  ResetChoice.thisDevice => 'Resetting…',
  ResetChoice.everywhere => 'Deleting…',
};

String? otherDevicesLine(int? otherDevices) => switch (otherDevices) {
  null => 'Your other devices, when they next connect',
  0 => null,
  1 => 'Your other device, when it next connects',
  final int count => 'Your $count other devices, when they next connect',
};

bool typedExactly(String typed, String words) =>
    typed.trim().toLowerCase() == words;

Future<bool> _syncOn(BuildContext context) async {
  final ProviderContainer container = ProviderScope.containerOf(
    context,
    listen: false,
  );
  final ProviderSubscription<Future<bool>> enabled = container
      .listen<Future<bool>>(
        syncEnabledProvider.future,
        (Future<bool>? _, Future<bool> next) {},
      );
  try {
    return await enabled.read();
  } on Exception catch (error) {
    debugPrint('Reset could not read whether sync is on: $error');
    return false;
  } finally {
    enabled.close();
  }
}

Future<bool> confirmDeleteAll(BuildContext context) async {
  final bool syncOn = await _syncOn(context);
  if (!context.mounted) {
    return false;
  }
  return _showResetFlow(context, syncOn: syncOn);
}

Future<void> showSyncDeleteAll(BuildContext context) =>
    _showResetFlow(context, syncOn: true);

Future<bool> _showResetFlow(
  BuildContext context, {
  required bool syncOn,
}) async {
  final bool? reset = await showConfirmFrame<bool>(
    context,
    builder: (BuildContext _) => SyncDeleteAllDialog(syncOn: syncOn),
  );
  return reset ?? false;
}

void restartOnboardingAfterReset(WidgetRef ref) {
  ref.invalidate(settingsDataControllerProvider);
  ref.invalidate(settingsControllerProvider);
  ref.invalidate(appSettingsProvider);
  ref.invalidate(onboardingControllerProvider);
  ref.invalidate(onboardingGateProvider);
}

enum _ResetStep { choose, thisDevice, everywhereList, lastCheck }

class SyncDeleteAllDialog extends ConsumerStatefulWidget {
  const SyncDeleteAllDialog({super.key, this.syncOn = true});

  final bool syncOn;

  @override
  ConsumerState<SyncDeleteAllDialog> createState() =>
      _SyncDeleteAllDialogState();
}

class _SyncDeleteAllDialogState extends ConsumerState<SyncDeleteAllDialog> {
  final TextEditingController _typed = TextEditingController();
  late _ResetStep _step = widget.syncOn
      ? _ResetStep.choose
      : _ResetStep.thisDevice;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _open(_ResetStep step) {
    _typed.clear();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _keep() => Navigator.of(context).maybePop(false);

  Future<void> _reset(ResetChoice choice) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    _announce(resetUnderWayLabel(choice));
    final DataActionResult result = await _resetFor(choice);
    if (!mounted) {
      return;
    }
    switch (result) {
      case DataActionSucceeded():
        restartOnboardingAfterReset(ref);
        setState(() => _busy = false);
        Navigator.of(context).pop(true);
      case DataActionFailed(:final String message):
        setState(() {
          _busy = false;
          _error = message;
        });
        _announce(message);
      case DataActionDismissed():
        setState(() => _busy = false);
    }
  }

  void _announce(String message) => SemanticsService.sendAnnouncement(
    View.of(context),
    message,
    Directionality.of(context),
  );

  Future<DataActionResult> _resetFor(ResetChoice choice) async {
    try {
      final SettingsDataController controller = await ref.read(
        settingsDataControllerProvider.future,
      );
      return await controller.resetApplication(choice);
    } on Exception catch (error) {
      debugPrint('Settings reset failed: $error');
      return const DataActionFailed(resetFailedMessage);
    }
  }

  int? _otherDevices() {
    if (!widget.syncOn) {
      return 0;
    }
    final AsyncValue<List<JournalDevice>> devices = ref.watch(
      journalDevicesProvider,
    );
    return switch (devices) {
      AsyncData<List<JournalDevice>>(:final List<JournalDevice> value)
          when value.isNotEmpty =>
        value.where((JournalDevice device) => !device.isThisDevice).length,
      AsyncData<List<JournalDevice>>() => null,
      AsyncError<List<JournalDevice>>() => null,
      AsyncLoading<List<JournalDevice>>() => _devicesStillLoading,
    };
  }

  bool _changesWaiting() {
    if (!widget.syncOn) {
      return false;
    }
    final SyncStatus? status = ref.watch(syncStatusProvider).value;
    return status is WaitingStatus || status is UploadingStatus;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: !_busy,
      child: KeyedSubtree(
        key: ValueKey<_ResetStep>(_step),
        child: switch (_step) {
          _ResetStep.choose => _chooseScreen(context),
          _ResetStep.thisDevice => _thisDeviceScreen(context),
          _ResetStep.everywhereList => _everywhereListScreen(context),
          _ResetStep.lastCheck => _lastCheckScreen(context),
        },
      ),
    );
  }

  ConfirmFrameChoice get _keepChoice => ConfirmFrameChoice(
    key: resetKeepKey,
    label: keepJournalLabel,
    onPressed: _busy ? null : _keep,
  );

  Widget _chooseScreen(BuildContext context) {
    final TargetPlatform platform = Theme.of(context).platform;
    return ConfirmFrame(
      title: syncDeleteTitle,
      safe: _keepChoice,
      children: <Widget>[
        const SizedBox(height: _sectionGap),
        _ResetChoiceRow(
          key: removeFromThisDeviceKey,
          title: thisDeviceChoiceLabel(platform),
          message: removeFromThisDeviceMessage,
          onPressed: () => _open(_ResetStep.thisDevice),
        ),
        const SizedBox(height: _choiceGap),
        _ResetChoiceRow(
          key: deleteEverywhereKey,
          title: everywhereLabel,
          message: everywhereChoiceMessage,
          onPressed: () => _open(_ResetStep.everywhereList),
        ),
      ],
    );
  }

  Widget _thisDeviceScreen(BuildContext context) {
    final TargetPlatform platform = Theme.of(context).platform;
    final int? otherDevices = _otherDevices();
    final String? recoveryLine = switch (otherDevices) {
      0 when widget.syncOn => onlyDeviceMessage,
      null => maybeOnlyDeviceMessage,
      _ => null,
    };
    return ConfirmFrame(
      title: resetThisDeviceTitle(platform),
      message: resetThisDeviceMessage(platform),
      safe: _keepChoice,
      action: _resetAction(
        label: resetThisDeviceAction(platform),
        words: deleteWord,
        choice: ResetChoice.thisDevice,
      ),
      children: <Widget>[
        if (_changesWaiting()) _Line(unsyncedChangesLostMessage),
        if (recoveryLine != null) _Line(recoveryLine),
        ..._wordField(deleteWord, ResetChoice.thisDevice),
      ],
    );
  }

  Widget _everywhereListScreen(BuildContext context) {
    final TargetPlatform platform = Theme.of(context).platform;
    final int? otherDevices = _otherDevices();
    final String? othersLine = otherDevices == _devicesStillLoading
        ? null
        : otherDevicesLine(otherDevices);
    return ConfirmFrame(
      title: deleteEverywhereTitle,
      safe: _keepChoice,
      action: ConfirmFrameChoice(
        key: resetConfirmKey,
        label: continueLabel,
        onPressed: () => _open(_ResetStep.lastCheck),
      ),
      children: <Widget>[
        _Line(erasedFromLabel),
        const SizedBox(height: _lineGap),
        _Bullet(yourServerLabel),
        _Bullet(thisDeviceChoiceLabel(platform)),
        if (othersLine != null) _Bullet(othersLine),
        _Line(recoveryWontHelpMessage),
      ],
    );
  }

  Widget _lastCheckScreen(BuildContext context) => ConfirmFrame(
    title: lastCheckTitle,
    message: lastCheckMessage,
    safe: _keepChoice,
    action: _resetAction(
      label: deleteJournalEverywhereLabel,
      words: deleteEverywhereWords,
      choice: ResetChoice.everywhere,
    ),
    children: _wordField(deleteEverywhereWords, ResetChoice.everywhere),
  );

  ConfirmFrameChoice _resetAction({
    required String label,
    required String words,
    required ResetChoice choice,
  }) => ConfirmFrameChoice(
    key: resetConfirmKey,
    label: _busy ? resetUnderWayLabel(choice) : label,
    danger: true,
    onPressed: _busy || !typedExactly(_typed.text, words)
        ? null
        : () => _reset(choice),
  );

  List<Widget> _wordField(String words, ResetChoice choice) {
    final String label = typeToConfirmLabel(words);
    final String? error = _error;
    return <Widget>[
      const SizedBox(height: _sectionGap),
      ExcludeSemantics(child: Text(label, style: context.textStyles.labelSans)),
      const SizedBox(height: _fieldLabelGap),
      SettingsTextField(
        key: resetWordFieldKey,
        controller: _typed,
        enabled: !_busy,
        semanticLabel: label,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        textInputAction: TextInputAction.done,
        onChanged: (String _) => setState(() => _error = null),
        onSubmitted: (String typed) {
          if (!_busy && typedExactly(typed, words)) {
            _reset(choice);
          }
        },
      ),
      if (error != null) ...<Widget>[
        const SizedBox(height: _lineGap),
        Semantics(
          liveRegion: true,
          child: Text(
            error,
            style: context.textStyles.captionSans.copyWith(
              color: context.colors.dangerInk,
            ),
          ),
        ),
      ],
    ];
  }
}

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: _lineGap),
    child: Text(
      text,
      style: confirmMessageStyle.copyWith(color: context.colors.inkSoft),
    ),
  );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final TextStyle style = confirmMessageStyle.copyWith(
      color: context.colors.ink,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ExcludeSemantics(
            child: Container(
              width: _bulletSize,
              height: _bulletSize,
              decoration: BoxDecoration(
                color: context.colors.dangerInk,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: _bulletGap),
          Expanded(child: Text(text, style: style)),
        ],
      ),
    );
  }
}

class _ResetChoiceRow extends StatelessWidget {
  const _ResetChoiceRow({
    super.key,
    required this.title,
    required this.message,
    required this.onPressed,
  });

  final String title;
  final String message;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final FieldNotesTextStyles textStyles = context.textStyles;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(_choiceRadius),
    );
    return Pressable(
      label: title,
      hint: message,
      onPressed: onPressed,
      borderRadius: radius,
      builder: (BuildContext context, bool hovered) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _choiceMinHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardLight,
            border: Border.all(color: colors.line, width: 1.5),
            borderRadius: radius,
          ),
          child: Padding(
            padding: _choicePadding,
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(title, style: textStyles.labelSans),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: textStyles.captionSans.copyWith(
                      color: colors.mutedDeep,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
