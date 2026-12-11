import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/onboarding/onboarding_controller.dart';
import 'package:field_notes/features/onboarding/onboarding_gate.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../journal_data_controller.dart';
import '../settings_data_controller.dart';
import '../settings_providers.dart';

const String resetTitle = 'Reset Field Notes?';
const String resetMessage =
    'This erases every entry, photo, mood and setting on this device, then '
    'Field Notes starts again from the welcome screen, like a new install. '
    "It can't be undone.";
const String resetApplicationLabel = 'Reset application';
const String keepJournalLabel = 'Keep my journal';

const String syncDeleteTitle = 'Reset Field Notes';
const String resetThisDeviceLabel = 'Reset this device';
const String removeFromThisDeviceMessage =
    'Erases the journal, keys and media here, then starts again from the '
    'welcome screen. Your other devices and your server keep everything.';
const String deleteEverywhereThenResetLabel = 'Delete everywhere, then reset';
const String deleteJournalEverywhereMessage =
    'Erases the journal from your server and every device the next time they '
    'connect, then starts this device again from the welcome screen. '
    "This can't be undone.";
const String removeFromThisDeviceLabel = 'Remove from this device';
const String deleteJournalEverywhereLabel = 'Delete journal everywhere';
const String deleteEverywhereConfirmLabel =
    'Type "delete" to confirm deleting everywhere';
const String deleteEverywhereWord = 'delete';

const Key removeFromThisDeviceKey = ValueKey<String>('sync-delete-remove');
const Key deleteEverywhereKey = ValueKey<String>('sync-delete-everywhere');

Future<bool> _syncOn(BuildContext context) async {
  final ProviderContainer? container = context
      .findAncestorWidgetOfExactType<UncontrolledProviderScope>()
      ?.container;
  if (container == null) {
    return false;
  }
  final ProviderSubscription<Future<bool>> enabled = container
      .listen<Future<bool>>(
        syncEnabledProvider.future,
        (Future<bool>? _, Future<bool> next) {},
      );
  try {
    return await enabled.read();
  } finally {
    enabled.close();
  }
}

Future<bool> confirmDeleteAll(BuildContext context) async {
  final bool syncOn = await _syncOn(context);
  if (!context.mounted) {
    return false;
  }
  if (syncOn) {
    await showSyncDeleteAll(context);
    return false;
  }
  return showConfirmDialog(
    context,
    title: resetTitle,
    message: resetMessage,
    confirmLabel: resetApplicationLabel,
    cancelLabel: keepJournalLabel,
    danger: true,
  );
}

void restartOnboardingAfterReset(WidgetRef ref) {
  ref.invalidate(settingsDataControllerProvider);
  ref.invalidate(settingsControllerProvider);
  ref.invalidate(appSettingsProvider);
  ref.invalidate(onboardingControllerProvider);
  ref.invalidate(onboardingGateProvider);
}

Future<void> showSyncDeleteAll(BuildContext context) => showSyncFlow<void>(
  context,
  builder: (BuildContext dialogContext) => const SyncDeleteAllDialog(),
);

class SyncDeleteAllDialog extends ConsumerStatefulWidget {
  const SyncDeleteAllDialog({super.key});

  @override
  ConsumerState<SyncDeleteAllDialog> createState() =>
      _SyncDeleteAllDialogState();
}

class _SyncDeleteAllDialogState extends ConsumerState<SyncDeleteAllDialog> {
  final TextEditingController _confirm = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _typedDelete =>
      _confirm.text.trim().toLowerCase() == deleteEverywhereWord;

  Future<void> _reset(ResetChoice choice) async {
    if (_busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final DataActionResult result = await _resetFor(choice);
    if (!mounted) {
      return;
    }
    switch (result) {
      case DataActionSucceeded():
        restartOnboardingAfterReset(ref);
        Navigator.of(context).pop();
      case DataActionFailed(:final String message):
        setState(() {
          _busy = false;
          _error = message;
        });
      case DataActionDismissed():
        setState(() => _busy = false);
    }
  }

  Future<DataActionResult> _resetFor(ResetChoice choice) async {
    try {
      final SettingsDataController controller = await ref.read(
        settingsDataControllerProvider.future,
      );
      return await controller.resetApplication(choice);
    } catch (error) {
      debugPrint('Settings reset failed: $error');
      return const DataActionFailed(resetFailedMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? error = _error;
    return PopScope<void>(
      canPop: !_busy,
      child: SyncFlowFrame(
        title: syncDeleteTitle,
        content: <Widget>[
          _SyncDeleteChoice(
            title: resetThisDeviceLabel,
            message: removeFromThisDeviceMessage,
          ),
          _SyncDeleteChoice(
            title: deleteEverywhereThenResetLabel,
            message: deleteJournalEverywhereMessage,
          ),
          SyncFlowField(
            label: deleteEverywhereConfirmLabel,
            controller: _confirm,
            enabled: !_busy,
            onChanged: (String _) => setState(() => _error = null),
          ),
          if (error != null) SyncFlowError(message: error),
        ],
        actions: <SyncFlowAction>[
          SyncFlowAction(
            label: syncCancelLabel,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          SyncFlowAction(
            key: removeFromThisDeviceKey,
            label: resetThisDeviceLabel,
            onPressed: _busy ? null : () => _reset(ResetChoice.thisDevice),
          ),
          SyncFlowAction(
            key: deleteEverywhereKey,
            label: deleteEverywhereThenResetLabel,
            danger: true,
            onPressed: _busy || !_typedDelete
                ? null
                : () => _reset(ResetChoice.everywhere),
          ),
        ],
      ),
    );
  }
}

class _SyncDeleteChoice extends StatelessWidget {
  const _SyncDeleteChoice({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(title, style: context.textStyles.labelSans),
          const SizedBox(height: 2),
          Text(message, style: syncFlowHintStyle(context)),
        ],
      ),
    );
  }
}
