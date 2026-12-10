import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/journal/application_reset.dart';
import 'package:field_notes/data/journal/drift_journal_repository.dart';
import 'package:field_notes/data/media/filesystem_media_store.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/data/sync/engine/pull_cycle.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/domain/models/models.dart' as domain;
import 'package:field_notes/domain/services/export_service.dart';
import 'package:field_notes/domain/services/media_store.dart';
import 'package:field_notes/features/data/export_delivery.dart';
import 'package:field_notes/features/data/export_runner.dart';
import 'package:field_notes/features/settings/journal_data_controller.dart';
import 'package:field_notes/features/settings/settings_data_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/sync_overrides.dart';
import 'support/recording_reminder_scheduler.dart';

class _UnusedExport implements ExportService, ExportDelivery {
  @override
  Future<ExportBundle> buildBundle() async =>
      fail('Free up space never exports');

  @override
  Future<ExportOutcome> deliver({
    required List<int> zipBytes,
    required String fileName,
  }) async => fail('Free up space never exports');
}

class _QueuedCollector {
  _QueuedCollector(this._results);

  final List<MediaCollection> _results;
  int _next = 0;

  Future<MediaCollection> call() async => _results[_next++];
}

SettingsDataController _freeUpController(
  Future<MediaCollection> Function() reclaim,
) {
  final AppDatabase database = AppDatabase(NativeDatabase.memory());
  addTearDown(database.close);
  final _UnusedExport export = _UnusedExport();
  Future<void> neverReset() async => fail('Free up space never resets');
  return JournalDataController(
    exportRunner: ExportRunner(exportService: export, delivery: export),
    reclaim: reclaim,
    applicationReset: ApplicationReset(
      database: database,
      reminders: RecordingReminderScheduler(),
    ),
    syncOn: false,
    wipeLocally: neverReset,
    removeThisDevice: neverReset,
    eraseEverywhere: neverReset,
  );
}

Matcher _succeeded(String message) => isA<DataActionSucceeded>().having(
  (DataActionSucceeded result) => result.message,
  'message',
  message,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('Free up space reports the space and files it freed', () async {
    final SettingsDataController controller = _freeUpController(
      _QueuedCollector(<MediaCollection>[
        const MediaCollection(files: 9, bytes: 14680064),
        const MediaCollection(files: 1, bytes: 2048),
        MediaCollection.none,
      ]).call,
    );

    expect(
      await controller.reclaimSpace(),
      _succeeded('Freed 14 MB: 9 leftover files deleted'),
    );
    expect(
      await controller.reclaimSpace(),
      _succeeded('Freed 2 KB: 1 leftover file deleted'),
    );
    expect(
      await controller.reclaimSpace(),
      _succeeded('Nothing to free up. Every file is still in use.'),
    );
  });

  test('collecting garbage counts the bytes it deleted', () async {
    final AppDatabase database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final Directory root = await Directory.systemTemp.createTemp(
      'fn_free_up_media',
    );
    addTearDown(() => root.delete(recursive: true));
    final ChangeRecorder recorder = ChangeRecorder(database);
    final FilesystemMediaStore store = FilesystemMediaStore(
      database: database,
      recorder: recorder,
      root: root,
      clock: () => 0,
    );
    final DriftJournalRepository journal = DriftJournalRepository(
      database,
      recorder: recorder,
      clock: () => 0,
    );
    final domain.MediaBlob small = await store.putBytes(
      bytes: const <int>[1, 2, 3],
      mime: 'image/jpeg',
      kind: domain.MediaKind.photo,
    );
    final domain.MediaBlob larger = await store.putBytes(
      bytes: const <int>[4, 5, 6, 7, 8],
      mime: 'image/jpeg',
      kind: domain.MediaKind.photo,
    );
    final domain.MediaBlob kept = await store.putBytes(
      bytes: const <int>[9, 9, 9, 9],
      mime: 'audio/mp4',
      kind: domain.MediaKind.audio,
    );
    final domain.Day day = await journal.ensureDayForDate('2026-06-10');
    await journal.createEntry(
      dayId: day.id,
      type: domain.EntryType.voice,
      mediaId: kept.id,
    );

    final MediaCollection collected = await store.collectGarbage();

    expect(collected, const MediaCollection(files: 2, bytes: 8));
    expect(File(store.absolutePath(small)).existsSync(), isFalse);
    expect(File(store.absolutePath(larger)).existsSync(), isFalse);
    expect(File(store.absolutePath(kept)).existsSync(), isTrue);
  });

  test(
    'with sync on Free up space reports what the media cache freed',
    () async {
      final SyncTestDevice phone = SyncTestDevice('Phone');
      addTearDown(phone.dispose);
      final SyncTestMedia media = await SyncTestMedia.create(phone);
      final List<File> cached = <File>[];
      for (final int length in <int>[1024, 2048]) {
        final domain.MediaBlob blob = await media.store.putBytes(
          bytes: List<int>.generate(length, (int index) => index % 251),
          mime: 'audio/mp4',
          kind: domain.MediaKind.audio,
        );
        await phone.database
            .into(phone.database.syncMediaCache)
            .insert(
              SyncMediaCacheCompanion.insert(
                blobId: blob.id,
                uploaded: const Value(true),
              ),
            );
        cached.add(File(media.store.absolutePath(blob)));
      }
      await writeSyncState(phone.database, pullCompleteKey, pullCompleteValue);
      final SettingsDataController controller = _freeUpController(
        media.cache.reclaim,
      );

      expect(
        await controller.reclaimSpace(),
        _succeeded('Freed 3 KB: 2 leftover files deleted'),
      );
      for (final File file in cached) {
        expect(file.existsSync(), isFalse, reason: file.path);
      }
    },
  );

  test('a failed free up says nothing was removed', () async {
    final SettingsDataController controller = _freeUpController(
      () async => throw const FileSystemException('disk gone'),
    );

    expect(
      await controller.reclaimSpace(),
      isA<DataActionFailed>().having(
        (DataActionFailed result) => result.message,
        'message',
        'Free up space failed. Nothing was removed.',
      ),
    );
  });
}
