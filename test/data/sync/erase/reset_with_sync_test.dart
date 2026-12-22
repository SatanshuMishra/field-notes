import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/journal/application_reset.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/sync/engine/sync_engine.dart';
import 'package:field_notes/data/sync/erase/device_unlink_service.dart';
import 'package:field_notes/data/sync/erase/journal_erase_service.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:field_notes/domain/services/export_service.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/data/export_runner.dart';
import 'package:field_notes/features/settings/journal_data_controller.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../features/settings/support/recording_reminder_scheduler.dart';
import '../../../support/sync_overrides.dart';
import '../../../sync/support/relay_fixture.dart';

class _UnusedExport implements ExportService, ExportDelivery {
  @override
  Future<ExportBundle> buildBundle() async => fail('A reset never exports');

  @override
  Future<ExportOutcome> deliver({
    required List<int> zipBytes,
    required String fileName,
  }) async => fail('A reset never exports');
}

SettingsDataController _resetFor(SyncTestDevice device, SyncTestMedia media) {
  final LocalJournalWipe wipe = LocalJournalWipe(
    database: device.database,
    keyStore: device.keyStore,
    deleteAll: JournalDeleteAllService(
      database: device.database,
      mediaRoot: media.root,
    ),
  );
  final _UnusedExport export = _UnusedExport();
  return JournalDataController(
    exportRunner: ExportRunner(exportService: export, delivery: export),
    reclaim: () async => fail('A reset never frees up space'),
    applicationReset: ApplicationReset(reminders: RecordingReminderScheduler()),
    syncOn: true,
    wipeLocally: ({required bool startAgain}) =>
        wipe.wipe(startAgain: startAgain),
    removeThisDevice: ({required bool startAgain}) => DeviceUnlinkService(
      database: device.database,
      keyStore: device.keyStore,
      wipe: wipe,
      network: device.network,
    ).removeThisDevice(startAgain: startAgain),
    eraseEverywhere: ({required bool startAgain}) => JournalEraseService(
      database: device.database,
      keyStore: device.keyStore,
      wipe: wipe,
    ).eraseEverywhere(startAgain: startAgain),
  );
}

Future<void> _note(SyncTestDevice device, String text) async {
  final domain.Day day = await device.journal.ensureDayForDate('2026-12-20');
  await device.journal.createEntry(
    dayId: day.id,
    type: domain.EntryType.text,
    textContent: text,
  );
}

Future<void> _sync(SyncTestDevice device) async {
  final SyncEngine engine = device.engine();
  await engine.start();
  await engine.syncNow();
  await device.disposeEngines();
}

Future<void> _refuseLocalDelete(SyncTestDevice device) =>
    device.database.customStatement(
      'CREATE TRIGGER refuse_local_delete BEFORE DELETE ON entries '
      "BEGIN SELECT RAISE(ABORT, 'refused'); END",
    );

Future<List<String?>> _notes(SyncTestDevice device) async => <String?>[
  for (final Entry entry
      in await device.database.select(device.database.entries).get())
    entry.textContent,
];

int _relayRecords(RelayFixture relay, String accountId) =>
    relay.app.database.count(
      'SELECT count(*) FROM records WHERE account_id = ?',
      <Object?>[accountId],
    );

Future<void> _expectEmptyWithoutKeys(SyncTestDevice device) async {
  expect(await device.database.select(device.database.entries).get(), isEmpty);
  expect(await device.database.select(device.database.days).get(), isEmpty);
  expect(await device.keyStore.readDeviceKeys(), isNull);
  expect(await device.keyStore.readJournalKeys(), isNull);
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late RelayFixture relay;
  late List<SyncTestDevice> devices;

  setUp(() async {
    relay = await RelayFixture.start(rateBurst: 1000);
    devices = <SyncTestDevice>[];
  });

  tearDown(() async {
    for (final SyncTestDevice device in devices) {
      await device.dispose();
    }
    await relay.dispose();
  });

  SyncTestDevice device(String name) {
    final SyncTestDevice created = SyncTestDevice(name);
    devices.add(created);
    return created;
  }

  test('a device stays registered when its reset fails', () async {
    final SyncTestDevice mac = await enrolDevice(relay, device('Mac'));
    final SyncTestDevice phone = await pairDevice(relay, mac, device('Phone'));
    final SyncTestMedia phoneMedia = await SyncTestMedia.create(phone);
    await _note(phone, 'kept through a failed reset');
    await _refuseLocalDelete(phone);

    final DataActionResult result = await _resetFor(
      phone,
      phoneMedia,
    ).resetApplication(ResetChoice.thisDevice);

    expect(result, isA<DataActionFailed>());
    expect(await _notes(phone), <String>['kept through a failed reset']);
    expect(relay.isActiveDevice(await mac.deviceId()), isTrue);
    expect(relay.isActiveDevice(await phone.deviceId()), isTrue);
  });

  test('this device resets while the server cannot be reached', () async {
    final SyncTestDevice phone = await enrolDevice(relay, device('Phone'));
    final SyncTestMedia phoneMedia = await SyncTestMedia.create(phone);
    await _note(phone, 'written before the server went away');
    await relay.stop();

    final DataActionResult result = await _resetFor(
      phone,
      phoneMedia,
    ).resetApplication(ResetChoice.thisDevice);

    expect(result, isA<DataActionSucceeded>());
    await _expectEmptyWithoutKeys(phone);
  });

  test('the only synced device can be reset', () async {
    final SyncTestDevice phone = await enrolDevice(relay, device('Phone'));
    final SyncTestMedia phoneMedia = await SyncTestMedia.create(phone);
    final String accountId = relay.accountOf(await phone.deviceId());
    await _note(phone, 'the only copy on a device');
    await _sync(phone);
    final int recordsBefore = _relayRecords(relay, accountId);
    expect(recordsBefore, greaterThan(0));

    final DataActionResult result = await _resetFor(
      phone,
      phoneMedia,
    ).resetApplication(ResetChoice.thisDevice);

    expect(result, isA<DataActionSucceeded>());
    await _expectEmptyWithoutKeys(phone);
    expect(_relayRecords(relay, accountId), recordsBefore);
  });

  test('a failed local step says the server copy is gone', () async {
    final SyncTestDevice mac = await enrolDevice(relay, device('Mac'));
    final SyncTestDevice phone = await pairDevice(relay, mac, device('Phone'));
    final SyncTestMedia phoneMedia = await SyncTestMedia.create(phone);
    final String accountId = relay.accountOf(await phone.deviceId());
    await _note(phone, 'about to be erased everywhere');
    await _sync(phone);
    expect(_relayRecords(relay, accountId), greaterThan(0));
    await _refuseLocalDelete(phone);

    final DataActionResult result = await _resetFor(
      phone,
      phoneMedia,
    ).resetApplication(ResetChoice.everywhere);

    expect(
      result,
      isA<DataActionFailed>().having(
        (DataActionFailed failed) => failed.message,
        'message',
        "Your server copy is gone, but this device wasn't reset. Try again.",
      ),
    );
    expect(_relayRecords(relay, accountId), 0);
  });
}
