import 'dart:io';

import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/settings/settings_keys.dart';
import 'package:field_notes/data/sync/change_recorder.dart';
import 'package:field_notes/domain/services/delete_all_service.dart';
import 'package:field_notes/domain/settings/onboarding_status.dart';
import 'package:flutter/foundation.dart';

typedef UploadCanceller = Future<void> Function();

typedef AfterErase = Future<void> Function();

const String resetLeftoversKey = 'reset_leftovers';

final class LocalJournalWipe {
  LocalJournalWipe({
    required AppDatabase database,
    required this._keyStore,
    required this._deleteAll,
    this._workDirectories = const <Directory>[],
    this._cancelUploads,
    this._clock = DateTime.now,
  }) : _db = database;

  static const List<String> keptStates = <String>[
    ChangeRecorder.nodeIdKey,
    ChangeRecorder.lastClockKey,
  ];

  final AppDatabase _db;
  final KeyStore _keyStore;
  final DeleteAllService _deleteAll;
  final List<Directory> _workDirectories;
  final UploadCanceller? _cancelUploads;
  final DateTime Function() _clock;

  Future<void> wipe({bool startAgain = false, AfterErase? afterErase}) async {
    await _cancelUploadsBestEffort();
    final DeleteAllResult erased = await _deleteAll.deleteAll(
      alongside: () => _eraseAlongside(startAgain: startAgain),
    );
    if (afterErase != null) {
      await afterErase();
      await _clearSyncStatesBestEffort();
    }
    final bool keysCleared = await _wipeKeysBestEffort();
    final FolderDeletion work = await _deleteWorkDirectories();
    await _cancelUploadsBestEffort();
    final bool everythingWent =
        !erased.leftFilesBehind && keysCleared && !work.leftBehind;
    if (everythingWent) {
      await _forgetLeftoversBestEffort();
    }
  }

  Future<void> _eraseAlongside({required bool startAgain}) async {
    await _db.delete(_db.syncOutbox).go();
    await _db.delete(_db.syncRecordSeqs).go();
    await _db.delete(_db.syncTextBases).go();
    await _db.delete(_db.syncHeldStates).go();
    await _db.delete(_db.syncUploads).go();
    await _db.delete(_db.syncMediaCache).go();
    await _db.delete(_db.journalSettings).go();
    await _clearSyncStates();
    if (startAgain) {
      await _db.delete(_db.settings).go();
      await _db
          .into(_db.settings)
          .insert(
            SettingsCompanion.insert(
              key: SettingsKeys.onboardingStatus,
              value: OnboardingStatus.pending.id,
            ),
          );
    }
    await _db
        .into(_db.settings)
        .insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: resetLeftoversKey,
            value: _clock().toUtc().toIso8601String(),
          ),
        );
  }

  Future<void> _clearSyncStates() => (_db.delete(
    _db.syncStates,
  )..where((t) => t.key.isNotIn(keptStates))).go();

  Future<void> _clearSyncStatesBestEffort() async {
    try {
      await _clearSyncStates();
    } on Exception catch (error) {
      debugPrint('Reset could not clear the sync state again: $error');
    }
  }

  Future<void> _cancelUploadsBestEffort() async {
    try {
      await _cancelUploads?.call();
    } on Exception catch (error) {
      debugPrint('Reset could not cancel uploads: $error');
    }
  }

  Future<bool> _wipeKeysBestEffort() async {
    try {
      await _keyStore.wipe();
      return true;
    } on Exception catch (error) {
      debugPrint('Reset could not clear the stored keys: $error');
      return false;
    }
  }

  Future<FolderDeletion> _deleteWorkDirectories() async {
    var deletion = FolderDeletion.nothing;
    for (final Directory directory in _workDirectories) {
      deletion += await deleteFolderBestEffort(directory);
    }
    return deletion;
  }

  Future<void> _forgetLeftoversBestEffort() async {
    try {
      await (_db.delete(
        _db.settings,
      )..where((t) => t.key.equals(resetLeftoversKey))).go();
    } on Exception catch (error) {
      debugPrint('Reset could not clear its leftover marker: $error');
    }
  }
}
