import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:flutter/foundation.dart';

const Duration oldDeviceAfter = Duration(days: 30);

enum DeviceGroupKind {
  thisDevice('this device'),
  alsoSyncing('also syncing'),
  notSeenForAMonth('not seen for a month');

  const DeviceGroupKind(this.label);

  final String label;
}

@immutable
final class DeviceGroup {
  DeviceGroup(this.kind, List<JournalDevice> devices)
    : devices = List<JournalDevice>.unmodifiable(devices);

  final DeviceGroupKind kind;
  final List<JournalDevice> devices;
}

DeviceGroupKind deviceGroupOf(JournalDevice device, DateTime now) {
  if (device.isThisDevice) {
    return DeviceGroupKind.thisDevice;
  }
  return now.toUtc().difference(device.lastSeenAt) > oldDeviceAfter
      ? DeviceGroupKind.notSeenForAMonth
      : DeviceGroupKind.alsoSyncing;
}

int _mostRecentFirst(JournalDevice a, JournalDevice b) {
  final int bySeen = b.lastSeenAt.compareTo(a.lastSeenAt);
  return bySeen != 0 ? bySeen : a.deviceId.compareTo(b.deviceId);
}

List<DeviceGroup> groupDevices(List<JournalDevice> devices, DateTime now) {
  final List<DeviceGroup> groups = <DeviceGroup>[
    for (final DeviceGroupKind kind in DeviceGroupKind.values)
      DeviceGroup(
        kind,
        <JournalDevice>[
          for (final JournalDevice device in devices)
            if (deviceGroupOf(device, now) == kind) device,
        ]..sort(_mostRecentFirst),
      ),
  ];
  return List<DeviceGroup>.unmodifiable(<DeviceGroup>[
    for (final DeviceGroup group in groups)
      if (group.devices.isNotEmpty) group,
  ]);
}
