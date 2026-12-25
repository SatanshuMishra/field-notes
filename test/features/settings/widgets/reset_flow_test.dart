import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart' show AppDatabase;
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/data/sync/devices/device_service.dart';
import 'package:field_notes/data/sync/engine/sync_status.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/settings_fields/settings_fields.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/settings/sections/data_section.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/features/settings/widgets/delete_all_dialog.dart';
import 'package:field_notes/state/database_provider.dart';
import 'package:field_notes/state/media_provider.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/sync_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../../app/support/app_shell_harness.dart';
import '../../../support/sync_overrides.dart';
import '../support/settings_harness.dart';

const int _pollLimit = 250;
const Duration _pollStep = Duration(milliseconds: 20);
const Duration _frameStep = Duration(milliseconds: 50);
const Set<TargetPlatform> _threePlatforms = <TargetPlatform>{
  TargetPlatform.android,
  TargetPlatform.windows,
  TargetPlatform.macOS,
};

class _TemporaryPaths extends PathProviderPlatform {
  _TemporaryPaths(this.path);

  final String path;

  @override
  Future<String?> getTemporaryPath() async => path;
}

final class _Journal {
  _Journal(this.database, this.home);

  final AppDatabase database;
  final Directory home;

  Future<int> entryCount() async =>
      (await database.select(database.entries).get()).length;

  Future<void> write(String text) async {
    final DriftJournalRepository journal = DriftJournalRepository(
      database,
      recorder: ChangeRecorder(database),
    );
    final Day day = await journal.ensureDayForDate('2026-12-21');
    await journal.createEntry(
      dayId: day.id,
      type: EntryType.text,
      textContent: text,
    );
  }
}

Future<_Journal> _journalWithOneEntry(WidgetTester tester) async {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(() => tester.runAsync(database.close));
  final Directory home = (await tester.runAsync(
    () => Directory.systemTemp.createTemp('fn_reset_flow'),
  ))!;
  addTearDown(() => tester.runAsync(() => home.delete(recursive: true)));
  final PathProviderPlatform previous = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _TemporaryPaths(p.join(home.path, 'tmp'));
  addTearDown(() => PathProviderPlatform.instance = previous);
  final _Journal journal = _Journal(database, home);
  await tester.runAsync(() => journal.write('A line I want to keep.'));
  return journal;
}

List<Override> _realJournal(_Journal journal) {
  final Set<Object> real = <Object>{
    journalRepositoryProvider,
    settingsRepositoryProvider,
  };
  return <Override>[
    for (final Override override in shellOverrides())
      if (!real.contains(override.origin)) override,
    databaseProvider.overrideWithValue(journal.database),
    mediaRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(journal.home.path, 'media')),
    ),
    mediaDraftsRootProvider.overrideWith(
      (Ref ref) async => Directory(p.join(journal.home.path, 'drafts')),
    ),
    keyStoreProvider.overrideWithValue(KeyStore(MemorySecureValues())),
  ];
}

List<JournalDevice> _devices({required int others}) {
  final DateTime seen = DateTime.utc(2026, 12, 20);
  return <JournalDevice>[
    for (int index = 0; index <= others; index++)
      JournalDevice(
        deviceId: 'device-$index',
        name: 'Device $index',
        createdAt: seen,
        lastSeenAt: seen,
        isThisDevice: index == 0,
      ),
  ];
}

List<Override> _syncOn({
  required FakeSettingsDataController controller,
  int otherDevices = 5,
}) {
  return <Override>[
    ...syncOnOverrides(
      status: SyncedStatus(DateTime.utc(2026, 12, 20)),
      devices: _devices(others: otherDevices),
    ),
    settingsDataControllerProvider.overrideWith((Ref ref) async => controller),
  ];
}

List<Override> _syncOnWithServer(
  Future<List<JournalDevice>> Function() answer,
) => <Override>[
  for (final Override override in _syncOn(
    controller: FakeSettingsDataController(),
  ))
    if (override.origin != journalDevicesProvider) override,
  journalDevicesProvider.overrideWith((Ref ref) => answer()),
];

Future<void> _pumpDataPage(
  WidgetTester tester,
  List<Override> overrides,
  TargetPlatform platform,
) async {
  useWideSurface(tester);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: overrides,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: fieldNotesTheme(platform: platform),
        home: Scaffold(
          body: SingleChildScrollView(
            child: DataSection(onFeedback: (String _) {}),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapReset(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(SettingsActionButton, 'Reset'));
  await tester.pumpAndSettle();
}

Future<void> _until(WidgetTester tester, bool Function() reached) async {
  for (int poll = 0; poll < _pollLimit && !reached(); poll++) {
    await tester.runAsync(() => Future<void>.delayed(_pollStep));
    await tester.pump(_frameStep);
  }
  expect(reached(), isTrue, reason: 'the condition never held');
}

Finder get _wordField => find.descendant(
  of: find.byKey(resetWordFieldKey),
  matching: find.byType(EditableText),
);

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_wordField, text);
  await tester.pump();
}

bool _actionOn(WidgetTester tester) {
  final Widget button = tester.widget(find.byKey(resetConfirmKey));
  return switch (button) {
    StickerButton(:final VoidCallback? onPressed) => onPressed != null,
    PhoneSheetButton(:final VoidCallback? onPressed) => onPressed != null,
    _ => throw StateError('No reset button: ${button.runtimeType}'),
  };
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

bool _focusWithin(Key key) {
  final BuildContext? focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) {
    return false;
  }
  bool within = focused.widget.key == key;
  focused.visitAncestorElements((Element element) {
    within = within || element.widget.key == key;
    return !within;
  });
  return within;
}

String _deviceWord(TargetPlatform platform) => switch (platform) {
  TargetPlatform.windows => 'PC',
  TargetPlatform.macOS => 'Mac',
  _ => 'phone',
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('only the word delete turns the reset button on', (
    WidgetTester tester,
  ) async {
    final _Journal journal = await _journalWithOneEntry(tester);
    await _pumpDataPage(tester, _realJournal(journal), TargetPlatform.android);
    await _tapReset(tester);

    expect(find.text('Reset this phone?'), findsOneWidget);
    final Map<String, bool> turnsOn = <String, bool>{};
    for (final String typed in <String>[
      '',
      'del',
      'delete now',
      'delete',
      'DELETE',
      ' delete ',
    ]) {
      await _type(tester, typed);
      turnsOn[typed] = _actionOn(tester);
    }

    expect(turnsOn, <String, bool>{
      '': false,
      'del': false,
      'delete now': false,
      'delete': true,
      'DELETE': true,
      ' delete ': true,
    });
  });

  testWidgets('a second reset asks for the word again', (
    WidgetTester tester,
  ) async {
    final _Journal journal = await _journalWithOneEntry(tester);
    await _pumpDataPage(tester, _realJournal(journal), TargetPlatform.android);
    await _tapReset(tester);
    await _type(tester, 'delete');
    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pump();
    await _until(tester, () => find.byKey(resetConfirmKey).evaluate().isEmpty);
    expect(await tester.runAsync(journal.entryCount), 0);
    await tester.runAsync(() => journal.write('Written after the reset.'));

    await _tapReset(tester);

    expect(find.text('Reset this phone?'), findsOneWidget);
    expect(tester.widget<EditableText>(_wordField).controller.text, isEmpty);
    expect(_actionOn(tester), isFalse);
    expect(await tester.runAsync(journal.entryCount), 1);
  });

  testWidgets('keep my journal has focus and changes nothing', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _threePlatforms) {
      await _onPlatform(platform, () async {
        final _Journal journal = await _journalWithOneEntry(tester);
        await _pumpDataPage(tester, _realJournal(journal), platform);
        await _tapReset(tester);

        final Finder keep = find.byKey(resetKeepKey);
        final Finder action = find.byKey(resetConfirmKey);
        expect(_focusWithin(resetKeepKey), isTrue, reason: '$platform');
        final bool actionLeads =
            confirmChoicesInOrder(
              platform,
              safe: const SizedBox(key: ValueKey<String>('safe')),
              action: const SizedBox(key: ValueKey<String>('action')),
            ).first.key ==
            const ValueKey<String>('action');
        final Rect keepRect = tester.getRect(keep);
        final Rect actionRect = tester.getRect(action);
        final bool actionFirst = keepRect.top == actionRect.top
            ? actionRect.left < keepRect.left
            : actionRect.top < keepRect.top;
        expect(actionFirst, actionLeads, reason: '$platform');

        await tester.tap(keep);
        await tester.pumpAndSettle();

        expect(find.text('Reset this ${_deviceWord(platform)}?'), findsNothing);
        expect(await tester.runAsync(journal.entryCount), 1);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('with sync on reset asks what to reset', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _threePlatforms) {
      await _onPlatform(platform, () async {
        final FakeSettingsDataController controller =
            FakeSettingsDataController();
        await _pumpDataPage(tester, _syncOn(controller: controller), platform);
        await _tapReset(tester);

        expect(find.text('Reset Field Notes'), findsOneWidget);
        final Finder thisDevice = find.byKey(removeFromThisDeviceKey);
        final Finder everywhere = find.byKey(deleteEverywhereKey);
        expect(
          find.descendant(
            of: thisDevice,
            matching: find.text('This ${_deviceWord(platform)}'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: thisDevice,
            matching: find.text(
              'Your server and other devices keep the journal.',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: everywhere, matching: find.text('Everywhere')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: everywhere,
            matching: find.text(
              'Deletes it from your server and all your devices.',
            ),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(resetKeepKey));
        await tester.pumpAndSettle();

        expect(find.text('Reset Field Notes'), findsNothing);
        expect(controller.resetChoices, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('a silent server does not hold back what a reset costs', (
    WidgetTester tester,
  ) async {
    final Completer<List<JournalDevice>> never =
        Completer<List<JournalDevice>>();
    final List<Override> overrides = _syncOnWithServer(() => never.future);
    await _pumpDataPage(tester, overrides, TargetPlatform.windows);
    await _tapReset(tester);
    await tester.tap(find.byKey(removeFromThisDeviceKey));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'If this is your only device, you need your recovery phrase to get '
        'the journal back.',
      ),
      findsOneWidget,
    );

    await _pumpDataPage(tester, overrides, TargetPlatform.windows);
    await _tapReset(tester);
    await tester.tap(find.byKey(deleteEverywhereKey));
    await tester.pumpAndSettle();

    expect(
      find.text('Your other devices, when they next connect'),
      findsOneWidget,
    );
  });

  testWidgets('the devices are known by the time a reset is chosen', (
    WidgetTester tester,
  ) async {
    final Map<int, bool> onlyDeviceLine = <int, bool>{};
    for (final int others in <int>[0, 2]) {
      await _pumpDataPage(
        tester,
        _syncOnWithServer(
          () => Future<List<JournalDevice>>.delayed(
            const Duration(milliseconds: 300),
            () => _devices(others: others),
          ),
        ),
        TargetPlatform.windows,
      );
      await _tapReset(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(removeFromThisDeviceKey));
      await tester.pump();

      expect(find.textContaining('If this is your only device'), findsNothing);
      onlyDeviceLine[others] = find
          .text(
            'Your server keeps the journal. You need your recovery phrase to '
            'get it back.',
          )
          .evaluate()
          .isNotEmpty;
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    }

    expect(onlyDeviceLine, <int, bool>{0: true, 2: false});
  });

  testWidgets('everywhere lists what is erased before the last check', (
    WidgetTester tester,
  ) async {
    final FakeSettingsDataController controller = FakeSettingsDataController();
    await _pumpDataPage(
      tester,
      _syncOn(controller: controller),
      TargetPlatform.android,
    );
    await _tapReset(tester);

    await tester.tap(find.byKey(deleteEverywhereKey));
    await tester.pumpAndSettle();

    expect(find.text('Delete from everywhere?'), findsOneWidget);
    expect(find.text('Your journal is erased from:'), findsOneWidget);
    expect(find.text('Your server'), findsOneWidget);
    expect(find.text('This phone'), findsOneWidget);
    expect(
      find.text('Your 5 other devices, when they next connect'),
      findsOneWidget,
    );
    expect(
      find.text("Your recovery phrase won't bring it back."),
      findsOneWidget,
    );
    expect(find.byKey(resetWordFieldKey), findsNothing);
    expect(controller.resetChoices, isEmpty);
  });

  testWidgets('only delete everywhere turns the last button on', (
    WidgetTester tester,
  ) async {
    final FakeSettingsDataController controller = FakeSettingsDataController();
    await _pumpDataPage(
      tester,
      _syncOn(controller: controller),
      TargetPlatform.macOS,
    );
    await _tapReset(tester);
    await tester.tap(find.byKey(deleteEverywhereKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pumpAndSettle();

    expect(find.text('Last check'), findsOneWidget);
    final Map<String, bool> turnsOn = <String, bool>{};
    for (final String typed in <String>[
      '',
      'delete',
      'everywhere',
      'delete everywhere',
      'Delete Everywhere',
      ' delete everywhere ',
    ]) {
      await _type(tester, typed);
      turnsOn[typed] = _actionOn(tester);
    }

    expect(turnsOn, <String, bool>{
      '': false,
      'delete': false,
      'everywhere': false,
      'delete everywhere': true,
      'Delete Everywhere': true,
      ' delete everywhere ': true,
    });
    expect(controller.resetChoices, isEmpty);
  });

  testWidgets('a failed reset shows its message on the same screen', (
    WidgetTester tester,
  ) async {
    final FakeSettingsDataController controller = FakeSettingsDataController(
      resetResult: const DataActionFailed('The journal could not be erased.'),
    );
    await _pumpDataPage(tester, <Override>[
      ...syncOffOverrides(),
      settingsDataControllerProvider.overrideWith(
        (Ref ref) async => controller,
      ),
    ], TargetPlatform.macOS);
    await _tapReset(tester);
    await _type(tester, 'delete');
    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pumpAndSettle();

    expect(controller.resetChoices, <ResetChoice>[ResetChoice.thisDevice]);
    expect(find.text('Reset this Mac?'), findsOneWidget);
    expect(find.text('The journal could not be erased.'), findsOneWidget);
    expect(_actionOn(tester), isTrue);
  });

  testWidgets('a reset under way says so until it ends', (
    WidgetTester tester,
  ) async {
    for (final TargetPlatform platform in _threePlatforms) {
      await _onPlatform(platform, () async {
        final Completer<void> gate = Completer<void>();
        await _pumpDataPage(
          tester,
          _syncOn(controller: FakeSettingsDataController(gate: gate)),
          platform,
        );
        await _tapReset(tester);
        await tester.tap(find.byKey(removeFromThisDeviceKey));
        await tester.pumpAndSettle();
        await _type(tester, 'delete');
        expect(find.text('Resetting…'), findsNothing);

        await tester.tap(find.byKey(resetConfirmKey));
        await tester.pump();

        expect(find.text('Resetting…'), findsOneWidget, reason: '$platform');
        expect(_actionOn(tester), isFalse);

        gate.complete();
        await tester.pumpAndSettle();

        expect(find.text('Resetting…'), findsNothing, reason: '$platform');
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  testWidgets('deleting everywhere says so until it ends', (
    WidgetTester tester,
  ) async {
    final Completer<void> gate = Completer<void>();
    await _pumpDataPage(
      tester,
      _syncOn(
        controller: FakeSettingsDataController(
          gate: gate,
          resetResult: const DataActionFailed('Not deleted.'),
        ),
      ),
      TargetPlatform.android,
    );
    await _tapReset(tester);
    await tester.tap(find.byKey(deleteEverywhereKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pumpAndSettle();
    await _type(tester, 'delete everywhere');

    await tester.tap(find.byKey(resetConfirmKey));
    await tester.pump();

    expect(find.text('Deleting…'), findsOneWidget);
    expect(_actionOn(tester), isFalse);

    gate.complete();
    await tester.pumpAndSettle();

    expect(find.text('Deleting…'), findsNothing);
    expect(find.text('Not deleted.'), findsOneWidget);
    expect(_actionOn(tester), isTrue);
  });

  testWidgets('Escape closes the reset and changes nothing', (
    WidgetTester tester,
  ) async {
    final FakeSettingsDataController controller = FakeSettingsDataController();
    await _pumpDataPage(tester, <Override>[
      ...syncOffOverrides(),
      settingsDataControllerProvider.overrideWith(
        (Ref ref) async => controller,
      ),
    ], TargetPlatform.macOS);
    await _tapReset(tester);
    await _type(tester, 'delete');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(find.text('Reset this Mac?'), findsNothing);
    expect(controller.resetChoices, isEmpty);
  });
}
