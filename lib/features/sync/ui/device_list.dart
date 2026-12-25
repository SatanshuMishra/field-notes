import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/icons/chevron_glyph.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/hover_style.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/features/calendar/model/calendar_month.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'add_device_sheet.dart';
import 'device_groups.dart';
import 'start_sync_flow.dart';

const String devicesTitle = 'Devices';
const String devicesBackLabel = 'Back to Sync & storage';
const String deviceRemoveLabel = 'Remove';
const String devicesUnavailableMessage = "Can't reach your server right now.";
const String devicesLockedMessage =
    'Your devices show here once Field Notes can open its keys.';
const String removeDeviceMessage =
    'It stops syncing. Nothing on it is deleted.';
const String deviceKeepLabel = 'Keep it';
const String devicesKeepLabel = 'Keep them';
const String removeDeviceFailedMessage =
    "That device couldn't be removed. Try again.";

const Key devicesBackKey = ValueKey<String>('devices-back');
const Key addADeviceKey = ValueKey<String>('devices-add');
const Key removeAllDevicesKey = ValueKey<String>('devices-remove-all');

Key deviceRowKey(String deviceId) => ValueKey<String>('device-row-$deviceId');

Key deviceRemoveKey(String deviceId) =>
    ValueKey<String>('device-remove-$deviceId');

String deviceCountLabel(int count) => '$count';

String syncedAgoLabel(DateTime at, DateTime now) =>
    'Synced ${relativeSyncTime(at, now)}';

String lastSeenLabel(DateTime lastSeen, DateTime now) {
  if (now.toUtc().difference(lastSeen) <= oldDeviceAfter) {
    return 'Last seen ${relativeSyncTime(lastSeen, now)}';
  }
  final DateTime local = lastSeen.toLocal();
  final String year = local.year == now.toLocal().year ? '' : ' ${local.year}';
  return 'Last seen ${local.day} ${monthName(local.month)}$year';
}

String deviceAddedLabel(DateTime createdAt) {
  final DateTime local = createdAt.toLocal();
  return 'Added ${local.day} ${monthName(local.month)} ${local.year}';
}

String removeDevicePrompt(String name) => 'Remove $name?';

String removeAllLabel(int count) => 'Remove all $count';

String removeAllPrompt(int count) => 'Remove $count devices?';

String removeAllMessage(List<String> names) =>
    '${_joinedNames(names)} stop syncing. Nothing on them is deleted.';

String notRemovedMessage(List<String> names) =>
    "${_joinedNames(names)} couldn't be removed. Try again.";

String _joinedNames(List<String> names) => switch (names.length) {
  0 => '',
  1 => names.single,
  _ => '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}',
};

typedef DeviceFeedback = void Function(String message);

typedef DeviceRemoval = Future<void> Function(String deviceId);

final Provider<DeviceRemoval> deviceRemovalProvider = Provider<DeviceRemoval>(
  (Ref ref) => (String deviceId) async {
    final DeviceService? devices = await ref.read(deviceServiceProvider.future);
    if (devices == null) {
      throw StateError('Sync has no device service');
    }
    await devices.remove(deviceId);
  },
);

const double _backExtent = 40;
const double _backGap = 14;
const double _backBorderWidth = 1.5;
const double _chevronSize = 14;
const double _groupGap = 16;
const BorderRadius _backRadius = BorderRadius.all(
  Radius.circular(_backExtent / 2),
);

class DevicesHeader extends StatelessWidget {
  const DevicesHeader({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? onBack = this.onBack;
    final Widget header = PageHeader(
      eyebrow: syncStorageKicker,
      title: devicesTitle,
      actions: <Widget>[
        StickerButton(
          key: addADeviceKey,
          label: addDeviceTitle,
          padTapTarget: true,
          onPressed: () => showAddDeviceSheet(context),
        ),
      ],
    );
    if (onBack == null) {
      return header;
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        _DevicesBack(onPressed: onBack),
        const SizedBox(width: _backGap),
        Expanded(child: header),
      ],
    );
  }
}

class _DevicesBack extends StatelessWidget {
  const _DevicesBack({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return Pressable(
      key: devicesBackKey,
      label: devicesBackLabel,
      onPressed: onPressed,
      shape: HoverShape.circle,
      borderRadius: _backRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => SizedBox.square(
        dimension: _backExtent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardLight,
            border: Border.all(color: colors.line, width: _backBorderWidth),
            shape: BoxShape.circle,
          ),
          child: HoverFill(
            hovered: hovered,
            shape: HoverShape.circle,
            borderRadius: _backRadius,
            position: DecorationPosition.background,
            child: Center(
              child: ChevronGlyph(
                pointsBack: true,
                color: colors.ink,
                size: _chevronSize,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class DeviceList extends ConsumerStatefulWidget {
  const DeviceList({super.key, required this.onFeedback, this.now});

  final DeviceFeedback onFeedback;
  final DateTime Function()? now;

  @override
  ConsumerState<DeviceList> createState() => _DeviceListState();
}

class _DeviceListState extends ConsumerState<DeviceList> {
  String? _open;
  bool _removing = false;

  void _toggle(String deviceId) =>
      setState(() => _open = _open == deviceId ? null : deviceId);

  String? _failureOf(Object error) => switch (error) {
    RelayException() => setupMessageFor(error),
    KeyAccessException() => keysLockedFix,
    LastDeviceException() || StateError() => removeDeviceFailedMessage,
    ArgumentError() => null,
    _ => throw error,
  };

  Future<String?> _removeOne(DeviceRemoval remove, JournalDevice device) async {
    try {
      await remove(device.deviceId);
      return null;
    } on RelayException catch (error) {
      return _failureOf(error);
    } on KeyAccessException catch (error) {
      return _failureOf(error);
    } on LastDeviceException catch (error) {
      return _failureOf(error);
    } on ArgumentError catch (error) {
      return _failureOf(error);
    } on StateError catch (error) {
      return _failureOf(error);
    }
  }

  Future<void> _removeAll(List<JournalDevice> devices) async {
    await _confirmedRemoval(
      devices,
      title: removeAllPrompt(devices.length),
      message: removeAllMessage(<String>[
        for (final JournalDevice device in devices) device.name,
      ]),
      confirmLabel: removeAllLabel(devices.length),
      cancelLabel: devicesKeepLabel,
    );
  }

  Future<void> _remove(JournalDevice device) async {
    await _confirmedRemoval(
      <JournalDevice>[device],
      title: removeDevicePrompt(device.name),
      message: removeDeviceMessage,
      confirmLabel: deviceRemoveLabel,
      cancelLabel: deviceKeepLabel,
    );
  }

  Future<void> _confirmedRemoval(
    List<JournalDevice> devices, {
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
  }) async {
    if (_removing || devices.any((JournalDevice d) => d.isThisDevice)) {
      return;
    }
    final bool confirmed = await showConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      danger: true,
    );
    if (!confirmed || !mounted) {
      return;
    }
    final ProviderContainer container = ProviderScope.containerOf(
      context,
      listen: false,
    );
    final DeviceRemoval remove = container.read(deviceRemovalProvider);
    setState(() => _removing = true);
    final List<(JournalDevice, String)> failed = <(JournalDevice, String)>[];
    try {
      for (final JournalDevice device in devices) {
        final String? failure = await _removeOne(remove, device);
        if (failure != null) {
          failed.add((device, failure));
        }
      }
    } finally {
      container.invalidate(journalDevicesProvider);
      if (mounted) {
        setState(() {
          _removing = false;
          _open = null;
        });
      }
    }
    if (failed.isEmpty) {
      return;
    }
    widget.onFeedback(
      devices.length == 1
          ? failed.single.$2
          : notRemovedMessage(<String>[
              for (final (JournalDevice device, String _) in failed)
                device.name,
            ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<JournalDevice>> devices = ref.watch(
      journalDevicesProvider,
    );
    return devices.when(
      skipLoadingOnRefresh: true,
      loading: () => const Align(
        alignment: Alignment.centerLeft,
        child: CrossHatchPlaceholder(width: 24, height: 24),
      ),
      error: (Object error, StackTrace stackTrace) => Text(
        error is KeyAccessException
            ? devicesLockedMessage
            : devicesUnavailableMessage,
        style: syncFlowHintStyle(context),
      ),
      data: (List<JournalDevice> devices) {
        final DateTime now = (widget.now ?? DateTime.now)().toUtc();
        return _groups(groupDevices(devices, now), now);
      },
    );
  }

  Widget _groups(List<DeviceGroup> groups, DateTime now) {
    final bool phone =
        resolveShellLayout(Theme.of(context).platform) == ShellLayout.bottomBar;
    if (!phone) {
      return SettingsSection.grouped(
        groups: <SettingsGroup>[
          for (final DeviceGroup group in groups)
            SettingsGroup(label: group.kind.label, rows: _rows(group, now)),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (int index = 0; index < groups.length; index++) ...<Widget>[
          if (index > 0) const SizedBox(height: _groupGap),
          SettingsSection(
            title: groups[index].kind.label,
            children: _rows(groups[index], now),
          ),
        ],
      ],
    );
  }

  List<Widget> _rows(DeviceGroup group, DateTime now) {
    final List<JournalDevice> devices = group.devices;
    final bool removesTogether =
        group.kind == DeviceGroupKind.notSeenForAMonth && devices.length > 1;
    return <Widget>[
      if (removesTogether)
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: MinTarget(
            child: SettingsActionButton(
              key: removeAllDevicesKey,
              label: removeAllLabel(devices.length),
              tone: SettingsActionTone.danger,
              onPressed: _removing ? null : () => _removeAll(devices),
            ),
          ),
        ),
      for (final JournalDevice device in devices)
        device.isThisDevice
            ? SettingsFieldRow(
                key: deviceRowKey(device.deviceId),
                label: device.name,
                description: syncedAgoLabel(device.lastSeenAt, now),
                control: const SizedBox.shrink(),
              )
            : _OtherDeviceRow(
                key: deviceRowKey(device.deviceId),
                device: device,
                detail: lastSeenLabel(device.lastSeenAt, now),
                open: _open == device.deviceId,
                busy: _removing,
                onToggle: () => _toggle(device.deviceId),
                onRemove: () => _remove(device),
              ),
    ];
  }
}

class _OtherDeviceRow extends StatelessWidget {
  const _OtherDeviceRow({
    super.key,
    required this.device,
    required this.detail,
    required this.open,
    required this.busy,
    required this.onToggle,
    required this.onRemove,
  });

  final JournalDevice device;
  final String detail;
  final bool open;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingsFieldRow(
          label: device.name,
          description: detail,
          expanded: open,
          onPressed: onToggle,
          control: RotatedBox(
            quarterTurns: open ? 1 : 3,
            child: ChevronGlyph(pointsBack: true, color: context.colors.muted),
          ),
        ),
        if (open)
          SettingsRowFrame(
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    deviceAddedLabel(device.createdAt),
                    style: context.textStyles.captionSans.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ),
                MinTarget(
                  child: SettingsActionButton(
                    key: deviceRemoveKey(device.deviceId),
                    label: deviceRemoveLabel,
                    tone: SettingsActionTone.danger,
                    onPressed: busy ? null : onRemove,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
