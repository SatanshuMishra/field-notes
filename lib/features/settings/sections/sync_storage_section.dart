import 'dart:async';

import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/icons/chevron_glyph.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/sync/ui/add_device_sheet.dart';
import 'package:field_notes/features/sync/ui/device_list.dart';
import 'package:field_notes/features/sync/ui/join_journal_flow.dart';
import 'package:field_notes/features/sync/ui/restore_flow.dart';
import 'package:field_notes/features/sync/ui/server_address_field.dart';
import 'package:field_notes/features/sync/ui/start_sync_flow.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings_feedback.dart';

const String turnOnSyncGroupLabel = 'turn on sync';
const String syncGroupLabel = 'sync';
const String serverAndDevicesGroupLabel = 'server & devices';
const String mediaGroupLabel = 'media';

const String syncOffIntroMac =
    'Your journal is stored only on this Mac. Turn on sync to keep it on your '
    'other devices too. Everything is encrypted before it leaves this Mac.';
const String syncOffIntroWindows =
    'Your journal is stored only on this PC. Turn on sync to keep it on your '
    'other devices too. Everything is encrypted before it leaves this PC.';
const String syncOffIntroPhone =
    'Your journal is only on this phone. Sync keeps it on your other devices, '
    'encrypted.';
const String startSyncCaptionMac =
    'First device. Needs your server address and an invite code.';
const String startSyncCaptionPhone =
    'First device. Server address and invite code.';
const String joinJournalCaptionMac =
    'You already sync on another device. Type the 8 words it shows.';
const String joinJournalCaptionPhone = 'Scan the code on your other device.';
const String restoreLabelTitle = 'Restore with recovery phrase';
const String restoreCaptionMac = 'You lost every device. Use your 12 words.';
const String restoreCaptionPhone = 'Use your 12 words.';
const double _actionRowMinHeight = 48;
const double _actionChevronSize = 20;
const double _statusDotSize = 8;
const double _devicesCountGap = 8;

const String syncNowLabel = 'Sync now';
const String pauseSyncLabel = 'Pause sync';
const String pauseSyncCaption =
    'Stops sending and receiving until you switch it back';
const String serverAddressCaption = 'Every device follows when you change it';
const String changeLabel = 'Change';
const String addDeviceCaption = 'Show a code to scan';
const String showCodeLabel = 'Show code';
const String keepMediaMacLabel = 'Keep all media on this device';
const String keepMediaMacCaption =
    'Download every photo, voice note and video in the background. On for '
    'Macs.';
const String keepMediaWindowsCaption =
    'Download every photo, voice note and video in the background. On for '
    'PCs.';

String syncOffIntroDesktop(TargetPlatform platform) =>
    platform == TargetPlatform.windows ? syncOffIntroWindows : syncOffIntroMac;

String keepMediaCaptionDesktop(TargetPlatform platform) =>
    platform == TargetPlatform.windows
    ? keepMediaWindowsCaption
    : keepMediaMacCaption;

const String keepMediaPhoneLabel = 'Keep all media on this phone';
const String keepMediaPhoneCaption = 'Off: videos download when you open them';
const String mobileDataLabel = 'Allow mobile data for media';
const String mobileDataCaption = 'Off: full videos move on Wi-Fi only';
const String devicesLabel = 'Devices';
const Key devicesRowKey = ValueKey<String>('sync-devices-row');
const String backgroundUploadsLabel = 'Background uploads';
const String batteryUnrestrictedLabel = 'Battery: Unrestricted';
const String batteryOptimisedLabel = 'Battery: Optimised';
const String changeAddressTitle = 'Change server address';
const String newServerAddressLabel = 'New server address';
const String mediaSettingFailedMessage = 'Could not save your media setting.';
const String syncActionFailedMessage = "That didn't work. Try again.";
const String connectedLabel = 'Connected';
const String offlineLabel = 'Offline';
const String unreachableLabel = "Can't reach your server";
const String offlineLine =
    "Changes on this device will sync when you're back online.";
const String syncingNowLabel = 'Syncing…';
const String syncedNowLabel = 'Synced';
const String tryAgainLabel = 'Try again';
const String syncFailedLabel = "Couldn't sync just now.";
const Duration syncNowShownFor = Duration(milliseconds: 1600);
const Duration syncedShownFor = Duration(seconds: 2);
const double syncNowMinWidth = 132;
const double _syncNowMarkSize = 13;
const double _syncNowSpinnerStroke = 1.8;

String videosTooLongLine(int count) => count == 1
    ? '1 video is too long to sync. It stays safe on this device.'
    : '$count videos are too long to sync. They stay safe on this device.';

String lastSyncedLabel(DateTime at, DateTime now) =>
    'Last synced ${relativeSyncTime(at, now)}';

String syncFailedLine(DateTime? lastSynced, DateTime now) => lastSynced == null
    ? syncFailedLabel
    : '$syncFailedLabel ${lastSyncedLabel(lastSynced, now)}.';

String syncConnectionLabel(SyncStatus status, DateTime now) => switch (status) {
  SyncedStatus() ||
  SyncingStatus() ||
  WaitingStatus() ||
  UploadingStatus() ||
  NotSyncedYetStatus() => connectedLabel,
  OfflineStatus() => offlineLabel,
  AttentionStatus(
    reason: AttentionReason.unreachable || AttentionReason.newServerUnreachable,
  ) =>
    unreachableLabel,
  PausedStatus() || AttentionStatus() => status.label(now),
};

Color syncConnectionTone(SyncStatus status, FieldNotesColors colors) =>
    switch (status) {
      SyncedStatus() ||
      SyncingStatus() ||
      WaitingStatus() ||
      UploadingStatus() ||
      NotSyncedYetStatus() => colors.sage,
      AttentionStatus() => colors.dangerInk,
      OfflineStatus() || PausedStatus() => colors.muted,
    };

Color syncStatusTone(SyncStatus status, FieldNotesColors colors) =>
    switch (status) {
      SyncedStatus() => colors.sage,
      SyncingStatus() => colors.inkSoft,
      WaitingStatus() || UploadingStatus() => colors.accentInk,
      AttentionStatus() => colors.dangerInk,
      OfflineStatus() || PausedStatus() || NotSyncedYetStatus() => colors.muted,
    };

class SyncClockRefresh extends StatefulWidget {
  const SyncClockRefresh({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<SyncClockRefresh> createState() => _SyncClockRefreshState();
}

class _SyncClockRefreshState extends State<SyncClockRefresh> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (Timer _) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

class SyncStorageSection extends ConsumerStatefulWidget {
  const SyncStorageSection({
    super.key,
    required this.settings,
    required this.onFeedback,
    this.onManageDevices,
  });

  final AppSettings settings;
  final SettingsFeedbackSink onFeedback;
  final VoidCallback? onManageDevices;

  @override
  ConsumerState<SyncStorageSection> createState() => _SyncStorageSectionState();
}

class _SyncStorageSectionState extends ConsumerState<SyncStorageSection> {
  late final AppLifecycleListener _lifecycle;
  DateTime? _lastSynced;
  bool _syncFailed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.invalidate(batteryExemptProvider),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  bool get _phone => syncFlowUsesSheet(context);

  @override
  Widget build(BuildContext context) {
    final bool? syncOn = ref.watch(syncEnabledProvider).value;
    if (syncOn == null) {
      return const SettingsSection.grouped(groups: <SettingsGroup>[]);
    }
    if (!syncOn) {
      return _syncOff();
    }
    ref.listen<AsyncValue<SyncStatus?>>(syncStatusProvider, (
      AsyncValue<SyncStatus?>? _,
      AsyncValue<SyncStatus?> next,
    ) {
      final SyncStatus? status = next.value;
      if (status is SyncedStatus) {
        setState(() {
          _syncFailed = _syncFailed && status.at == _lastSynced;
          _lastSynced = status.at;
        });
      }
    });
    final SyncStatus? status = ref.watch(syncStatusProvider).value;
    final String? address = ref.watch(relayAddressProvider).value;
    return SyncClockRefresh(
      builder: (BuildContext context) =>
          _phone ? _phoneOn(status, address) : _desktopOn(status, address),
    );
  }

  Widget _syncOff() {
    final bool phone = _phone;
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(
          label: turnOnSyncGroupLabel,
          rows: <Widget>[
            Text(
              phone
                  ? syncOffIntroPhone
                  : syncOffIntroDesktop(Theme.of(context).platform),
              style: context.textStyles.captionSans,
            ),
            SyncActionRow(
              label: startSyncTitle,
              description: phone ? startSyncCaptionPhone : startSyncCaptionMac,
              onPressed: () => startSync(context, ref),
            ),
            SyncActionRow(
              label: joinTitle,
              description: phone
                  ? joinJournalCaptionPhone
                  : joinJournalCaptionMac,
              onPressed: () => joinJournal(context, ref),
            ),
            SyncActionRow(
              label: restoreLabelTitle,
              description: phone ? restoreCaptionPhone : restoreCaptionMac,
              onPressed: () => restoreJournal(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Widget _desktopOn(SyncStatus? status, String? address) {
    final DateTime now = DateTime.now().toUtc();
    final List<JournalDevice>? devices = ref
        .watch(journalDevicesProvider)
        .value;
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(
          label: syncGroupLabel,
          rows: <Widget>[
            if (status != null)
              SettingsFieldRow(
                label: syncConnectionLabel(_shownStatus(status), now),
                leading: _statusDot(_shownStatus(status)),
                description: _lastSyncedLine(status, now),
                descriptionColor: _showsSyncFailure(status)
                    ? context.colors.dangerInk
                    : null,
                below: _videosTooLong(status),
                control: status is PausedStatus
                    ? const SizedBox.shrink()
                    : _syncNowButton(status),
              ),
            ..._fixRows(status),
            _pauseRow(status),
          ],
        ),
        SettingsGroup(
          label: serverAndDevicesGroupLabel,
          rows: <Widget>[
            SettingsFieldRow(
              label: serverAddressLabel,
              description: address ?? serverAddressCaption,
              control: _changeButton(),
            ),
            SettingsFieldRow(
              label: addDeviceTitle,
              description: addDeviceCaption,
              control: MinTarget(
                child: SettingsActionButton(
                  label: showCodeLabel,
                  onPressed: () => showAddDeviceSheet(context),
                ),
              ),
            ),
            _devicesRow(devices),
          ],
        ),
        SettingsGroup(
          label: mediaGroupLabel,
          rows: <Widget>[
            _keepMediaRow(
              label: keepMediaMacLabel,
              caption: keepMediaCaptionDesktop(Theme.of(context).platform),
            ),
          ],
        ),
      ],
    );
  }

  Widget _devicesRow(List<JournalDevice>? devices) {
    final String count = devices == null
        ? ''
        : deviceCountLabel(devices.length);
    return MinTarget(
      child: SettingsFieldRow(
        key: devicesRowKey,
        label: devicesLabel,
        semanticsValue: count,
        onPressed: widget.onManageDevices,
        control: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            Text(
              count,
              style: context.textStyles.labelSans.copyWith(
                color: context.colors.muted,
              ),
            ),
            const SizedBox(width: _devicesCountGap),
            ChevronGlyph(pointsBack: false, color: context.colors.muted),
          ],
        ),
      ),
    );
  }

  Widget? _videosTooLong(SyncStatus? status) =>
      status is SyncedStatus && status.videosTooLong > 0
      ? Text(
          videosTooLongLine(status.videosTooLong),
          style: context.textStyles.captionSans.copyWith(
            color: context.colors.ink,
          ),
        )
      : null;

  Widget _phoneOn(SyncStatus? status, String? address) {
    final DateTime now = DateTime.now().toUtc();
    final bool android = syncFlowOnAndroid(context);
    final List<JournalDevice>? devices = ref
        .watch(journalDevicesProvider)
        .value;
    final Widget? videosTooLong = _videosTooLong(status);
    return SettingsSection.grouped(
      groups: <SettingsGroup>[
        SettingsGroup(
          label: syncGroupLabel,
          rows: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (status != null) _statusPill(status, now),
                      if (videosTooLong != null) ...<Widget>[
                        const SizedBox(height: 6),
                        videosTooLong,
                      ],
                      if (address != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(address, style: syncFlowHintStyle(context)),
                      ],
                    ],
                  ),
                ),
                if (status is! PausedStatus) ...<Widget>[
                  const SizedBox(width: 12),
                  _syncNowButton(status),
                ],
              ],
            ),
            ..._fixRows(status),
            _pauseRow(status),
            _keepMediaRow(
              label: keepMediaPhoneLabel,
              caption: keepMediaPhoneCaption,
            ),
            if (android)
              SettingsFieldRow(
                label: mobileDataLabel,
                description: mobileDataCaption,
                control: SettingsToggle(
                  semanticLabel: mobileDataLabel,
                  value: widget.settings.allowMobileDataForMedia,
                  onChanged: (bool value) => _saveMedia(
                    () => ref
                        .read(settingsRepositoryProvider)
                        .setAllowMobileDataForMedia(value),
                  ),
                ),
              ),
            _devicesRow(devices),
            SettingsFieldRow(
              label: serverAddressLabel,
              description: address,
              control: _changeButton(),
            ),
            if (android) _backgroundUploadsRow(),
          ],
        ),
      ],
    );
  }

  Widget _statusPill(SyncStatus status, DateTime now) => SettingsStatusPill(
    label: status.label(now),
    dotColor: syncStatusTone(status, context.colors),
  );

  Widget _statusDot(SyncStatus status) => DecoratedBox(
    decoration: BoxDecoration(
      color: syncConnectionTone(status, context.colors),
      shape: BoxShape.circle,
    ),
    child: const SizedBox.square(dimension: _statusDotSize),
  );

  bool _showsSyncFailure(SyncStatus status) =>
      _syncFailed && status is! OfflineStatus && status is! PausedStatus;

  SyncStatus _shownStatus(SyncStatus status) => _showsSyncFailure(status)
      ? const AttentionStatus(AttentionReason.unreachable)
      : status;

  String? _lastSyncedLine(SyncStatus status, DateTime now) {
    final DateTime? at = status is SyncedStatus ? status.at : _lastSynced;
    if (_showsSyncFailure(status)) {
      return syncFailedLine(at, now);
    }
    if (status is OfflineStatus) {
      return offlineLine;
    }
    if (at != null) {
      return lastSyncedLabel(at, now);
    }
    return switch (status) {
      NotSyncedYetStatus() ||
      WaitingStatus() ||
      UploadingStatus() => status.label(now),
      _ => null,
    };
  }

  Widget _syncNowButton(SyncStatus? status) => MinTarget(
    child: SyncNowButton(
      onSync: status is OfflineStatus ? null : _syncNow,
      onSettled: _syncSettled,
    ),
  );

  void _syncSettled(bool synced) {
    if (mounted) {
      setState(() => _syncFailed = !synced);
    }
  }

  Future<bool> _syncNow() async {
    try {
      return await ref.read(syncEngineProvider).syncNow();
    } on Exception catch (error) {
      debugPrint('Sync now failed: $error');
      widget.onFeedback(syncActionFailedMessage);
      return false;
    }
  }

  Widget _changeButton() => MinTarget(
    child: SettingsActionButton(
      label: changeLabel,
      onPressed: () => showSyncFlow<void>(
        context,
        builder: (BuildContext flowContext) => const ChangeServerAddressFlow(),
      ),
    ),
  );

  Widget _pauseRow(SyncStatus? status) => SettingsFieldRow(
    label: pauseSyncLabel,
    description: pauseSyncCaption,
    control: SettingsToggle(
      semanticLabel: pauseSyncLabel,
      value: status is PausedStatus,
      onChanged: (bool value) =>
          _engineAction(() => ref.read(syncEngineProvider).pause(value)),
    ),
  );

  Widget _keepMediaRow({required String label, required String caption}) =>
      SettingsFieldRow(
        label: label,
        description: caption,
        control: SettingsToggle(
          semanticLabel: label,
          value: widget.settings.keepAllMediaOnDevice,
          onChanged: (bool value) => _saveMedia(
            () => ref
                .read(settingsRepositoryProvider)
                .setKeepAllMediaOnDevice(value),
          ),
        ),
      );

  List<Widget> _fixRows(SyncStatus? status) {
    if (status is! AttentionStatus) {
      return const <Widget>[];
    }
    final String? fix = status.fix;
    if (fix == null) {
      return const <Widget>[];
    }
    return <Widget>[
      Text(
        fix,
        style: context.textStyles.bodySans.copyWith(
          color: context.colors.dangerInk,
        ),
      ),
    ];
  }

  Widget _backgroundUploadsRow() {
    final bool? exempt = ref.watch(batteryExemptProvider).value;
    return SettingsFieldRow(
      label: backgroundUploadsLabel,
      description: switch (exempt) {
        true => batteryUnrestrictedLabel,
        false => batteryOptimisedLabel,
        null => null,
      },
      control: exempt == false
          ? StickerButton(
              label: openBatterySettingsLabel,
              variant: StickerButtonVariant.secondary,
              padTapTarget: true,
              onPressed: () => showBackgroundUploadsSheet(context, ref),
            )
          : const SizedBox.shrink(),
    );
  }

  Future<void> _engineAction(Future<void> Function() action) async {
    try {
      await action();
    } on Exception catch (error) {
      debugPrint('Sync action failed: $error');
      widget.onFeedback(syncActionFailedMessage);
    }
  }

  Future<void> _saveMedia(Future<void> Function() write) async {
    try {
      await write();
    } on Exception catch (error) {
      debugPrint('Media setting failed: $error');
      widget.onFeedback(mediaSettingFailedMessage);
    }
  }
}

class SyncActionRow extends StatelessWidget {
  const SyncActionRow({
    super.key,
    required this.label,
    required this.description,
    required this.onPressed,
  });

  final String label;
  final String description;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return Pressable(
      includeFocusSemantics: false,
      label: label,
      hint: description,
      onPressed: onPressed,
      placement: FocusRingPlacement.edge,
      borderRadius: Shapes.buttonBorderRadius,
      child: SettingsRowFrame(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: _actionRowMinHeight),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(label, style: context.textStyles.labelSans),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: context.textStyles.captionSans.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.chevron_right,
                size: _actionChevronSize,
                color: colors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final RegExp _leadingScheme = RegExp(r'^\s*https?://', caseSensitive: false);

String addressAfterScheme(String address) {
  final String rest = address.trim().replaceFirst(_leadingScheme, '');
  return rest.endsWith('/') ? rest.substring(0, rest.length - 1) : rest;
}

class ChangeServerAddressFlow extends ConsumerStatefulWidget {
  const ChangeServerAddressFlow({super.key});

  @override
  ConsumerState<ChangeServerAddressFlow> createState() =>
      _ChangeServerAddressFlowState();
}

class _ChangeServerAddressFlowState
    extends ConsumerState<ChangeServerAddressFlow> {
  final TextEditingController _address = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual<AsyncValue<String?>>(
      relayAddressProvider,
      (AsyncValue<String?>? _, AsyncValue<String?> next) =>
          _fillCurrent(next.value),
      fireImmediately: true,
    );
  }

  void _fillCurrent(String? current) {
    if (current == null || _address.text.isNotEmpty) {
      return;
    }
    final String shown = addressAfterScheme(current);
    _address.value = TextEditingValue(
      text: shown,
      selection: TextSelection.collapsed(offset: shown.length),
    );
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (_busy) {
      return;
    }
    final String typed = _address.text.trim();
    final Uri? address = readServerAddress(typed);
    if (address == null) {
      setState(
        () => _error = serverAddressRefusal('$serverAddressPrefix$typed'),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final String? failure = await ref
        .read(serverAddressProvider)
        .changeServerAddress(address);
    if (!mounted) {
      return;
    }
    if (failure == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _busy = false;
      _error = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final String? error = _error;
    return PopScope<void>(
      canPop: !_busy,
      child: SyncFlowFrame(
        title: changeAddressTitle,
        message: '$serverAddressCaption.',
        content: <Widget>[
          SyncFieldLabel(
            label: newServerAddressLabel,
            child: ServerAddressField(
              controller: _address,
              semanticLabel: newServerAddressLabel,
              enabled: !_busy,
              onSubmitted: (String _) => _change(),
            ),
          ),
          if (error != null) SyncFlowError(message: error),
        ],
        actions: <SyncFlowAction>[
          SyncFlowAction(
            label: syncCancelLabel,
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
          ),
          SyncFlowAction(
            label: changeLabel,
            primary: true,
            onPressed: _busy ? null : _change,
          ),
        ],
      ),
    );
  }
}

enum _SyncNowPhase { idle, syncing, synced }

class SyncNowButton extends StatefulWidget {
  const SyncNowButton({super.key, required this.onSync, this.onSettled});

  final Future<bool> Function()? onSync;
  final ValueChanged<bool>? onSettled;

  @override
  State<SyncNowButton> createState() => _SyncNowButtonState();
}

class _SyncNowButtonState extends State<SyncNowButton> {
  _SyncNowPhase _phase = _SyncNowPhase.idle;
  bool _failed = false;
  Timer? _timer;
  Completer<void>? _shown;

  @override
  void dispose() {
    _timer?.cancel();
    final Completer<void>? shown = _shown;
    if (shown != null && !shown.isCompleted) {
      shown.complete();
    }
    super.dispose();
  }

  Future<void> _press(Future<bool> Function() onSync) async {
    if (_phase != _SyncNowPhase.idle) {
      return;
    }
    setState(() => _phase = _SyncNowPhase.syncing);
    final Completer<void> shown = Completer<void>();
    _shown = shown;
    _timer = Timer(syncNowShownFor, shown.complete);
    bool synced = false;
    try {
      synced = await onSync();
    } finally {
      await shown.future;
      _finish(synced);
    }
  }

  void _finish(bool synced) {
    if (!mounted) {
      return;
    }
    setState(() {
      _failed = !synced;
      _phase = synced ? _SyncNowPhase.synced : _SyncNowPhase.idle;
    });
    widget.onSettled?.call(synced);
    if (synced) {
      _timer = Timer(syncedShownFor, _settle);
    }
  }

  void _settle() {
    if (mounted) {
      setState(() => _phase = _SyncNowPhase.idle);
    }
  }

  void _hold() {}

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final Future<bool> Function()? onSync = widget.onSync;
    return switch (_phase) {
      _SyncNowPhase.idle => SettingsActionButton(
        label: _failed && onSync != null ? tryAgainLabel : syncNowLabel,
        onPressed: onSync == null ? null : () => _press(onSync),
        minWidth: syncNowMinWidth,
      ),
      _SyncNowPhase.syncing => SettingsActionButton(
        label: syncingNowLabel,
        onPressed: _hold,
        minWidth: syncNowMinWidth,
        leading: SizedBox.square(
          dimension: _syncNowMarkSize,
          child: CircularProgressIndicator(
            color: colors.accentInk,
            backgroundColor: colors.ink16,
            strokeWidth: _syncNowSpinnerStroke,
          ),
        ),
      ),
      _SyncNowPhase.synced => SettingsActionButton(
        label: syncedNowLabel,
        onPressed: _hold,
        minWidth: syncNowMinWidth,
        leading: IconStickerGlyphIcon(
          glyph: IconStickerGlyph.check,
          color: colors.sage,
          size: _syncNowMarkSize,
        ),
      ),
    };
  }
}
