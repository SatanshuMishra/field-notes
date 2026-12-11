import 'package:field_notes/data/links/link_opener.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../journal_data_controller.dart';
import '../settings_data_controller.dart';
import '../settings_feedback.dart';
import '../settings_providers.dart';
import '../widgets/delete_all_dialog.dart';

export 'package:field_notes/data/links/link_opener.dart'
    show LinkOpener, openInBrowser;

typedef DeleteAllConfirmer = Future<bool> Function(BuildContext context);

const String freeUpSpaceLabel = 'Free up space';
const String freeUpSpaceDescription =
    'Delete photo, video and voice files left behind by entries you '
    'deleted. Entries you keep are not touched.';
const String resetApplicationRowLabel = 'Reset application';
const String resetApplicationDescription =
    'Erase every entry, photo, mood and setting on this device, then start '
    'again from the welcome screen.';
const String resetButtonLabel = 'Reset';
const String privacyPolicyLabel = 'Privacy policy';
const String privacyPolicyOpenLabel = 'Open';
const String privacyPolicyFailedMessage =
    "Couldn't open the privacy policy. Find it at "
    'github.com/SatanshuMishra/field-notes, in docs/privacy.md.';
final Uri privacyPolicyLink = Uri.parse(
  'https://github.com/SatanshuMishra/field-notes/blob/main/docs/privacy.md',
);

class DataSection extends ConsumerStatefulWidget {
  const DataSection({
    super.key,
    required this.onFeedback,
    this.confirmDelete = confirmDeleteAll,
    this.openLink = openInBrowser,
  });

  final SettingsFeedbackSink onFeedback;
  final DeleteAllConfirmer confirmDelete;
  final LinkOpener openLink;

  @override
  ConsumerState<DataSection> createState() => _DataSectionState();
}

class _DataSectionState extends ConsumerState<DataSection> {
  bool _exporting = false;
  bool _resetting = false;
  bool _reclaiming = false;

  @override
  Widget build(BuildContext context) {
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(
          label: 'your journal',
          rows: <Widget>[
            SettingsFieldRow(
              label: 'Export',
              description: 'Save a zip of every entry and photo.',
              control: SettingsActionButton(
                label: 'Export',
                onPressed: _exporting ? null : _runExport,
              ),
            ),
            SettingsFieldRow(
              label: freeUpSpaceLabel,
              description: freeUpSpaceDescription,
              control: SettingsActionButton(
                label: freeUpSpaceLabel,
                onPressed: _reclaiming ? null : _runReclaimSpace,
              ),
            ),
            SettingsFieldRow(
              label: privacyPolicyLabel,
              description:
                  'What Field Notes keeps, what the sync server sees, and how '
                  'to delete it.',
              control: SettingsActionButton(
                label: privacyPolicyOpenLabel,
                onPressed: _openPrivacyPolicy,
              ),
            ),
          ],
        ),
        SettingsGroup(
          label: 'erase',
          danger: true,
          rows: <Widget>[
            SettingsFieldRow(
              label: resetApplicationRowLabel,
              description: resetApplicationDescription,
              control: SettingsActionButton(
                label: resetButtonLabel,
                tone: SettingsActionTone.danger,
                onPressed: _resetting ? null : _runReset,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openPrivacyPolicy() async {
    bool opened;
    try {
      opened = await widget.openLink(privacyPolicyLink);
    } on PlatformException catch (error) {
      debugPrint('Opening the privacy policy failed: $error');
      opened = false;
    }
    if (!opened && mounted) {
      widget.onFeedback(privacyPolicyFailedMessage);
    }
  }

  Future<void> _runExport() async {
    if (_exporting) {
      return;
    }
    setState(() => _exporting = true);
    try {
      final SettingsDataController controller = await ref.read(
        settingsDataControllerProvider.future,
      );
      final DataActionResult result = await controller.export();
      if (!mounted) {
        return;
      }
      _report(result);
    } catch (error) {
      debugPrint('Settings export failed: $error');
      if (mounted) {
        widget.onFeedback('Export failed. Nothing was written.');
      }
    } finally {
      if (mounted) {
        setState(() => _exporting = false);
      }
    }
  }

  Future<void> _runReclaimSpace() async {
    if (_reclaiming) {
      return;
    }
    setState(() => _reclaiming = true);
    try {
      final SettingsDataController controller = await ref.read(
        settingsDataControllerProvider.future,
      );
      final DataActionResult result = await controller.reclaimSpace();
      if (!mounted) {
        return;
      }
      _report(result);
    } catch (error) {
      debugPrint('Settings free up space failed: $error');
      if (mounted) {
        widget.onFeedback(freeUpSpaceFailedMessage);
      }
    } finally {
      if (mounted) {
        setState(() => _reclaiming = false);
      }
    }
  }

  Future<void> _runReset() async {
    if (_resetting) {
      return;
    }
    setState(() => _resetting = true);
    try {
      final bool confirmed = await widget.confirmDelete(context);
      if (!mounted || !confirmed) {
        return;
      }
      final SettingsDataController controller = await ref.read(
        settingsDataControllerProvider.future,
      );
      final DataActionResult result = await controller.resetApplication(
        ResetChoice.thisDevice,
      );
      if (!mounted) {
        return;
      }
      switch (result) {
        case DataActionSucceeded():
          restartOnboardingAfterReset(ref);
        case DataActionFailed(:final String message):
          widget.onFeedback(message);
        case DataActionDismissed():
          return;
      }
    } catch (error) {
      debugPrint('Settings reset failed: $error');
      if (mounted) {
        widget.onFeedback(resetFailedMessage);
      }
    } finally {
      if (mounted) {
        setState(() => _resetting = false);
      }
    }
  }

  void _report(DataActionResult result) {
    switch (result) {
      case DataActionSucceeded(:final String message):
        widget.onFeedback(message);
      case DataActionFailed(:final String message):
        widget.onFeedback(message);
      case DataActionDismissed():
        return;
    }
  }
}
