import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/drafts/draft_paths.dart';
import 'package:field_notes/data/journal/application_reset.dart';
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/media/blob_paths.dart';
import 'package:field_notes/data/media/filesystem_media_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:field_notes/domain/services/export_service.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/data/export_runner.dart';
import 'package:field_notes/features/settings/journal_data_controller.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/recording_reminder_scheduler.dart';

class _UnusedExport implements ExportService, ExportDelivery {
  @override
  Future<ExportBundle> buildBundle() async => fail('A reset never exports');

  @override
  Future<ExportOutcome> deliver({
    required List<int> zipBytes,
    required String fileName,
  }) async => fail('A reset never exports');
}

final class _RecordedStep {
  _RecordedStep(this._database, this.name, this._runs);

  final AppDatabase _database;
  final String name;
  final List<({String step, int settingsRows})> _runs;

  Future<void> call() async {
    final int settingsRows =
        (await _database.select(_database.settings).get()).length;
    _runs.add((step: name, settingsRows: settingsRows));
  }
}

SettingsDataController _resetController({
  required AppDatabase database,
  required RecordingReminderScheduler reminders,
  required bool syncOn,
  required JournalResetStep wipeLocally,
  required JournalResetStep removeThisDevice,
  required JournalResetStep eraseEverywhere,
}) {
  final _UnusedExport export = _UnusedExport();
  return JournalDataController(
    exportRunner: ExportRunner(exportService: export, delivery: export),
    reclaim: () async => fail('A reset never frees up space'),
    applicationReset: ApplicationReset(
      database: database,
      reminders: reminders,
    ),
    syncOn: syncOn,
    wipeLocally: wipeLocally,
    removeThisDevice: removeThisDevice,
    eraseEverywhere: eraseEverywhere,
  );
}

Future<void> _storeDeviceSetting(AppDatabase database, String key) => database
    .into(database.settings)
    .insert(SettingsCompanion.insert(key: key, value: '1'));

Future<List<String>> _settingsKeys(AppDatabase database) async => <String>[
  for (final Setting row in await database.select(database.settings).get())
    row.key,
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  test('a reset erases the journal, its media, drafts and every setting and '
      'cancels reminders', () async {
    final Directory home = await Directory.systemTemp.createTemp(
      'fn_application_reset',
    );
    addTearDown(() => home.delete(recursive: true));
    final Directory mediaRoot = Directory(p.join(home.path, 'media'));
    final Directory drafts = Directory(p.join(home.path, draftsSubdir));
    await drafts.create(recursive: true);
    await File(p.join(drafts.path, '01J0000000000000000000000A$draftExtension'))
        .writeAsString('a line or two');
    final ChangeRecorder recorder = ChangeRecorder(database);
    final FilesystemMediaStore store = FilesystemMediaStore(
      database: database,
      recorder: recorder,
      root: mediaRoot,
      drafts: drafts,
      clock: () => 0,
    );
    final DriftJournalRepository journal = DriftJournalRepository(
      database,
      recorder: recorder,
      clock: () => 0,
    );
    final domain.MediaBlob blob = await store.putBytes(
      bytes: const <int>[1, 2, 3],
      mime: 'audio/mp4',
      kind: domain.MediaKind.audio,
    );
    final domain.Day day = await journal.ensureDayForDate('2026-06-10');
    await journal.createEntry(
      dayId: day.id,
      type: domain.EntryType.voice,
      mediaId: blob.id,
    );
    expect(File(store.absolutePath(blob)).existsSync(), isTrue);
    for (final String key in <String>[
      'text_size',
      'update_last_seen_version',
    ]) {
      await _storeDeviceSetting(database, key);
    }
    for (final String key in <String>[
      'meadow_key',
      'meadow_land_2027',
      'week_start',
    ]) {
      await database
          .into(database.journalSettings)
          .insert(JournalSettingsCompanion.insert(key: key, value: '1'));
    }
    final RecordingReminderScheduler reminders = RecordingReminderScheduler();
    final LocalJournalWipe wipe = LocalJournalWipe(
      database: database,
      keyStore: KeyStore(MemorySecureValues()),
      deleteAll: JournalDeleteAllService(
        database: database,
        mediaRoot: mediaRoot,
        draftsRoot: drafts,
      ),
    );

    await ApplicationReset(
      database: database,
      reminders: reminders,
    ).reset(wipe.wipe);

    expect(await database.select(database.days).get(), isEmpty);
    expect(await database.select(database.entries).get(), isEmpty);
    expect(await database.select(database.mediaBlobs).get(), isEmpty);
    expect(
      Directory(p.join(mediaRoot.path, blobsSubdir)).existsSync(),
      isFalse,
    );
    expect(drafts.existsSync(), isFalse);
    expect(await database.select(database.settings).get(), isEmpty);
    expect(await database.select(database.journalSettings).get(), isEmpty);
    expect(reminders.cancelCount, 1);
  });

  test(
    'with sync on each reset choice runs its own journal step first',
    () async {
      for (final (ResetChoice choice, String expected)
          in <(ResetChoice, String)>[
            (ResetChoice.thisDevice, 'remove this device'),
            (ResetChoice.everywhere, 'erase everywhere'),
          ]) {
        final AppDatabase fresh = AppDatabase(NativeDatabase.memory());
        addTearDown(fresh.close);
        await _storeDeviceSetting(fresh, 'text_size');
        final List<({String step, int settingsRows})> runs =
            <({String step, int settingsRows})>[];
        final RecordingReminderScheduler reminders =
            RecordingReminderScheduler();
        final SettingsDataController controller = _resetController(
          database: fresh,
          reminders: reminders,
          syncOn: true,
          wipeLocally: _RecordedStep(fresh, 'local wipe', runs).call,
          removeThisDevice: _RecordedStep(
            fresh,
            'remove this device',
            runs,
          ).call,
          eraseEverywhere: _RecordedStep(fresh, 'erase everywhere', runs).call,
        );

        final DataActionResult result = await controller.resetApplication(
          choice,
        );

        expect(result, isA<DataActionSucceeded>(), reason: '$choice');
        expect(runs, <({String step, int settingsRows})>[
          (step: expected, settingsRows: 1),
        ], reason: '$choice');
        expect(await _settingsKeys(fresh), isEmpty, reason: '$choice');
        expect(reminders.cancelCount, 1, reason: '$choice');
      }
    },
  );

  test(
    'a failed journal step leaves the device settings and reports the failure',
    () async {
      await _storeDeviceSetting(database, 'text_size');
      await _storeDeviceSetting(database, 'update_last_seen_version');
      final RecordingReminderScheduler reminders = RecordingReminderScheduler();
      Future<void> failingStep() async =>
          throw const FileSystemException('disk gone');
      final SettingsDataController controller = _resetController(
        database: database,
        reminders: reminders,
        syncOn: false,
        wipeLocally: failingStep,
        removeThisDevice: failingStep,
        eraseEverywhere: failingStep,
      );

      final DataActionResult result = await controller.resetApplication(
        ResetChoice.thisDevice,
      );

      expect(
        await _settingsKeys(database),
        unorderedEquals(<String>['text_size', 'update_last_seen_version']),
      );
      expect(reminders.cancelCount, 0);
      expect(
        result,
        isA<DataActionFailed>().having(
          (DataActionFailed failed) => failed.message,
          'message',
          'Reset failed. Your journal was not changed.',
        ),
      );
    },
  );
}
