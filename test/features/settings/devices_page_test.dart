import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/data/sync/relay_client.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/settings/settings.dart';
import 'package:field_notes/features/settings/sections/sync_storage_section.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/settings/settings_screen.dart';
import 'package:field_notes/features/settings/widgets/settings_phone_pages.dart';
import 'package:field_notes/features/settings/widgets/settings_tabs.dart';
import 'package:field_notes/features/sync/ui/device_list.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/support/app_shell_harness.dart';
import '../../support/sync_overrides.dart';
import 'support/fake_settings_repository.dart';
import 'support/settings_harness.dart';

const Size _phone = Size(384, 832);
const Size _desktop = Size(1280, 900);
const String _thisName = 'Field phone';
const Duration _toastGone = Duration(seconds: 10);

const List<TargetPlatform> _platforms = <TargetPlatform>[
  TargetPlatform.android,
  TargetPlatform.windows,
  TargetPlatform.macOS,
];

final DateTime _addedOn = DateTime(2026, 11, 20, 12);

JournalDevice _device(
  String id,
  String name, {
  required Duration seen,
  bool thisDevice = false,
}) => JournalDevice(
  deviceId: id,
  name: name,
  createdAt: _addedOn,
  lastSeenAt: DateTime.now().toUtc().subtract(seen),
  isThisDevice: thisDevice,
);

JournalDevice _this() => _device(
  'this',
  _thisName,
  seen: const Duration(minutes: 4),
  thisDevice: true,
);

List<JournalDevice> _six() => <JournalDevice>[
  _this(),
  _device('mac', 'Studio Mac', seen: const Duration(days: 3)),
  _device('ipad', 'Kitchen iPad', seen: const Duration(hours: 2)),
  _device('laptop', 'Old Laptop', seen: const Duration(days: 60)),
  _device('tablet', 'Spare tablet', seen: const Duration(days: 40)),
  _device('pc', 'Attic PC', seen: const Duration(days: 90)),
];

final class _Journal {
  _Journal(List<JournalDevice> devices, {this.refused = const <String>{}})
    : _devices = List<JournalDevice>.unmodifiable(devices);

  List<JournalDevice> _devices;
  final Set<String> refused;
  final List<String> asked = <String>[];

  List<JournalDevice> get devices => _devices;

  Future<void> remove(String deviceId) async {
    asked.add(deviceId);
    if (refused.contains(deviceId)) {
      throw const RelayUnreachable('the connection closed');
    }
    _devices = List<JournalDevice>.unmodifiable(<JournalDevice>[
      for (final JournalDevice device in _devices)
        if (device.deviceId != deviceId) device,
    ]);
  }
}

List<Override> _overrides(_Journal journal, SyncStatus status) {
  final List<Override> own = <Override>[
    journalDevicesProvider.overrideWith((Ref ref) async => journal.devices),
    deviceRemovalProvider.overrideWithValue(journal.remove),
    settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
    appSettingsProvider.overrideWith(
      (Ref ref) => Stream<AppSettings>.value(AppSettings.defaults),
    ),
    settingsDataControllerProvider.overrideWith(
      (Ref ref) async => FakeSettingsDataController(),
    ),
  ];
  final List<Override> sync = syncOnOverrides(status: status);
  bool replaced(Override override, List<Override> later) =>
      later.any((Override kept) => kept.origin == override.origin);
  return <Override>[
    for (final Override override in shellOverrides())
      if (!replaced(override, <Override>[...sync, ...own])) override,
    for (final Override override in sync)
      if (!replaced(override, own)) override,
    ...own,
  ];
}

Future<void> _onPlatform(
  TargetPlatform platform,
  Future<void> Function() body,
) async {
  debugDefaultTargetPlatformOverride = platform;
  try {
    await body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

bool _isPhone(TargetPlatform platform) => platform == TargetPlatform.android;

Future<void> _pumpSyncStorage(
  WidgetTester tester,
  TargetPlatform platform,
  _Journal journal, {
  SyncStatus? status,
}) async {
  tester.view.physicalSize = _isPhone(platform) ? _phone : _desktop;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: _overrides(
        journal,
        status ?? SyncedStatus(DateTime.now().toUtc()),
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: Builder(
          builder: (BuildContext context) => Scaffold(
            backgroundColor: context.colors.page,
            body: const SettingsScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final Finder tab = _isPhone(platform)
      ? find.text(SettingsTab.syncStorage.label)
      : find.byKey(settingsTabKey(SettingsTab.syncStorage));
  await tester.tap(tab.first);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openDevices(
  WidgetTester tester,
  TargetPlatform platform,
  _Journal journal,
) async {
  await _pumpSyncStorage(tester, platform, journal);
  await _tapVisible(tester, find.byKey(devicesRowKey));
}

double _top(WidgetTester tester, Finder finder) => tester.getTopLeft(finder).dy;

Finder _named(String name) =>
    find.descendant(of: find.byType(DeviceList), matching: find.text(name));

Finder _inDialog(Finder finder) =>
    find.descendant(of: find.byType(ConfirmFrame), matching: finder);

void main() {
  testWidgets('the devices row opens a page inside settings', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _platforms) {
      await _onPlatform(platform, () async {
        final _Journal journal = _Journal(_six());
        await _pumpSyncStorage(tester, platform, journal);

        final Finder row = find.byKey(devicesRowKey);
        expect(
          find.descendant(of: row, matching: find.text('Devices')),
          findsOneWidget,
          reason: '$platform',
        );
        expect(
          find.descendant(of: row, matching: find.text('6')),
          findsOneWidget,
          reason: '$platform',
        );
        final Route<Object?> settingsRoute = ModalRoute.of(
          tester.element(find.byType(SettingsScreen)),
        )!;

        await _tapVisible(tester, row);

        expect(find.byType(DeviceList), findsOneWidget, reason: '$platform');
        expect(find.byType(Dialog), findsNothing, reason: '$platform');
        expect(
          ModalRoute.of(tester.element(find.byType(DeviceList))),
          same(settingsRoute),
          reason: '$platform',
        );
        expect(
          find.descendant(
            of: find.byType(DevicesHeader),
            matching: find.text('sync & storage'),
          ),
          findsOneWidget,
          reason: '$platform',
        );
        expect(
          find.descendant(
            of: find.byType(DevicesHeader),
            matching: find.text('Devices'),
          ),
          findsOneWidget,
          reason: '$platform',
        );
        expect(find.byKey(addADeviceKey), findsOneWidget, reason: '$platform');
        expect(_named(_thisName), findsOneWidget, reason: '$platform');
        expect(find.byKey(devicesRowKey), findsNothing, reason: '$platform');

        if (_isPhone(platform)) {
          await _tapVisible(tester, find.byType(SettingsBackPill));
        } else {
          expect(find.byKey(settingsTabRailKey), findsOneWidget);
          await _tapVisible(tester, find.byKey(devicesBackKey));
        }

        expect(find.byType(DeviceList), findsNothing, reason: '$platform');
        expect(find.byKey(devicesRowKey), findsOneWidget, reason: '$platform');
      });
    }
  });

  testWidgets('devices are sorted into three groups', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.macOS,
    ]) {
      await _onPlatform(platform, () async {
        await _openDevices(tester, platform, _Journal(_six()));

        final List<String> order = <String>[
          'this device',
          _thisName,
          'also syncing',
          'Kitchen iPad',
          'Studio Mac',
          'not seen for a month',
          'Spare tablet',
          'Old Laptop',
          'Attic PC',
        ];
        final List<double> tops = <double>[
          for (final String text in order) _top(tester, _named(text)),
        ];
        for (int index = 1; index < tops.length; index++) {
          expect(
            tops[index],
            greaterThan(tops[index - 1]),
            reason: '$platform: ${order[index]} after ${order[index - 1]}',
          );
        }
        expect(
          find.descendant(
            of: find.byType(DeviceList),
            matching: find.text('Synced 4 minutes ago'),
          ),
          findsOneWidget,
          reason: '$platform',
        );

        await _openDevices(
          tester,
          platform,
          _Journal(<JournalDevice>[
            _this(),
            _device('pc', 'Attic PC', seen: const Duration(days: 90)),
          ]),
        );

        expect(_named('this device'), findsOneWidget, reason: '$platform');
        expect(_named('also syncing'), findsNothing, reason: '$platform');
        expect(
          _named('not seen for a month'),
          findsOneWidget,
          reason: '$platform',
        );
      });
    }
  });

  testWidgets('a device opens in place before it can be removed', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.windows,
    ]) {
      await _onPlatform(platform, () async {
        final _Journal journal = _Journal(<JournalDevice>[
          _this(),
          _device('mac', 'MacBook Air', seen: const Duration(days: 2)),
          _device('ipad', 'Kitchen iPad', seen: const Duration(days: 1)),
        ]);
        await _openDevices(tester, platform, journal);

        expect(find.text('Added 20 November 2026'), findsNothing);
        expect(find.byKey(deviceRemoveKey('mac')), findsNothing);

        await _tapVisible(tester, find.byKey(deviceRowKey('mac')));

        expect(
          find.descendant(
            of: find.byKey(deviceRowKey('mac')),
            matching: find.text('Added 20 November 2026'),
          ),
          findsOneWidget,
          reason: '$platform',
        );
        expect(find.byKey(deviceRemoveKey('mac')), findsOneWidget);

        await _tapVisible(tester, find.byKey(deviceRowKey('ipad')));

        expect(find.byKey(deviceRemoveKey('mac')), findsNothing);
        expect(find.byKey(deviceRemoveKey('ipad')), findsOneWidget);

        await _tapVisible(tester, find.byKey(deviceRowKey('mac')));
        await _tapVisible(tester, find.byKey(deviceRemoveKey('mac')));

        expect(_inDialog(find.text('Remove MacBook Air?')), findsOneWidget);
        expect(
          _inDialog(find.text('It stops syncing. Nothing on it is deleted.')),
          findsOneWidget,
        );
        expect(_inDialog(find.text('Remove')), findsOneWidget);

        await tester.tap(_inDialog(find.text('Keep it')));
        await tester.pumpAndSettle();

        expect(journal.asked, isEmpty, reason: '$platform');
        expect(_named('MacBook Air'), findsOneWidget, reason: '$platform');

        await _tapVisible(tester, find.byKey(deviceRemoveKey('mac')));
        await tester.tap(find.byKey(confirmDialogConfirmKey));
        await tester.pumpAndSettle();

        expect(journal.asked, <String>['mac'], reason: '$platform');
        expect(_named('MacBook Air'), findsNothing, reason: '$platform');
        expect(_named('Kitchen iPad'), findsOneWidget, reason: '$platform');
        expect(_named(_thisName), findsOneWidget, reason: '$platform');
      });
    }
  });

  testWidgets('old devices are removed together after one question', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.macOS,
    ]) {
      await _onPlatform(platform, () async {
        final _Journal journal = _Journal(
          <JournalDevice>[
            _this(),
            _device('pc', 'Attic PC', seen: const Duration(days: 90)),
            _device('tablet', 'Spare tablet', seen: const Duration(days: 40)),
            _device('laptop', 'Old Laptop', seen: const Duration(days: 60)),
          ],
          refused: <String>{'laptop'},
        );
        await _openDevices(tester, platform, journal);

        final Finder removeAll = find.byKey(removeAllDevicesKey);
        expect(
          find.descendant(of: removeAll, matching: find.text('Remove all 3')),
          findsOneWidget,
          reason: '$platform',
        );

        await _tapVisible(tester, removeAll);

        expect(find.byType(ConfirmFrame), findsOneWidget);
        for (final String name in <String>[
          'Spare tablet',
          'Old Laptop',
          'Attic PC',
        ]) {
          expect(
            _inDialog(find.textContaining(name)),
            findsOneWidget,
            reason: '$platform: the question names $name',
          );
        }

        await tester.tap(find.byKey(confirmDialogConfirmKey));
        await tester.pumpAndSettle();

        expect(find.byType(ConfirmFrame), findsNothing, reason: '$platform');
        expect(journal.asked, <String>[
          'tablet',
          'laptop',
          'pc',
        ], reason: '$platform');
        expect(_named('Spare tablet'), findsNothing, reason: '$platform');
        expect(_named('Attic PC'), findsNothing, reason: '$platform');
        expect(_named('Old Laptop'), findsOneWidget, reason: '$platform');
        expect(
          find.text("Old Laptop couldn't be removed. Try again."),
          findsOneWidget,
          reason: '$platform',
        );
        expect(find.byKey(removeAllDevicesKey), findsNothing);

        await tester.pump(_toastGone);
        await tester.pumpAndSettle();
      });
    }
  });

  testWidgets('the device in use has no remove button', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _platforms) {
      for (final List<JournalDevice> devices in <List<JournalDevice>>[
        <JournalDevice>[_this()],
        _six(),
      ]) {
        await _onPlatform(platform, () async {
          await _openDevices(tester, platform, _Journal(devices));
          final String reason = '$platform with ${devices.length} devices';

          expect(find.byKey(deviceRemoveKey('this')), findsNothing);
          await tester.tap(_named(_thisName));
          await tester.pumpAndSettle();

          expect(find.byKey(deviceRemoveKey('this')), findsNothing);
          expect(
            find.descendant(
              of: find.byKey(deviceRowKey('this')),
              matching: find.text('Remove'),
            ),
            findsNothing,
            reason: reason,
          );
          expect(find.byType(ConfirmFrame), findsNothing, reason: reason);
          if (devices.length == 1) {
            expect(find.text('Remove'), findsNothing, reason: reason);
            expect(find.byKey(removeAllDevicesKey), findsNothing);
          }
        });
      }
    }
  });

  testWidgets('a device removed elsewhere is sent to the data page', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _platforms) {
      await _onPlatform(platform, () async {
        await _pumpSyncStorage(
          tester,
          platform,
          _Journal(<JournalDevice>[_this()]),
          status: const AttentionStatus(AttentionReason.removed),
        );

        expect(
          find.text(
            'This device was removed from your journal. To erase it, open '
            'Data and choose Reset.',
          ),
          findsOneWidget,
          reason: '$platform',
        );
        expect(
          find.text('Remove from this device'),
          findsNothing,
          reason: '$platform',
        );
        final Finder section = find.byType(SyncStorageSection);
        expect(
          find.descendant(
            of: section,
            matching: find.byWidgetPredicate(
              (Widget widget) =>
                  (widget is StickerButton &&
                      widget.variant == StickerButtonVariant.danger) ||
                  (widget is SettingsActionButton &&
                      widget.tone == SettingsActionTone.danger),
            ),
          ),
          findsNothing,
          reason: '$platform',
        );
      });
    }
  });

  testWidgets('sync and storage says when videos are too long', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _platforms) {
      for (final (int count, String line) in <(int, String)>[
        (1, '1 video is too long to sync. It stays safe on this device.'),
        (2, '2 videos are too long to sync. They stay safe on this device.'),
      ]) {
        await _onPlatform(platform, () async {
          await _pumpSyncStorage(
            tester,
            platform,
            _Journal(<JournalDevice>[_this()]),
            status: SyncedStatus(DateTime.now().toUtc(), videosTooLong: count),
          );

          final Finder shown = find.text(line);
          expect(shown, findsOneWidget, reason: '$platform');
          expect(
            tester.widget<Text>(shown).style?.color,
            FieldNotesColors.light.ink,
            reason: '$platform',
          );
        });
      }

      await _onPlatform(platform, () async {
        await _pumpSyncStorage(
          tester,
          platform,
          _Journal(<JournalDevice>[_this()]),
        );

        expect(find.textContaining('too long to sync'), findsNothing);
      });
    }
  });
}
