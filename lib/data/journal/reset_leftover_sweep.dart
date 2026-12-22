import 'dart:io';

import 'package:field_notes/data/crypto/key_store.dart';
import 'package:field_notes/data/database/app_database.dart';
import 'package:field_notes/data/journal/journal_delete_all_service.dart';
import 'package:field_notes/data/media/blob_paths.dart';
import 'package:field_notes/data/media/capture_temp_sweep.dart';
import 'package:field_notes/data/sync/enrolment/enrolment_service.dart';
import 'package:field_notes/data/sync/erase/local_journal_wipe.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

final class ResetLeftoverSweep {
  ResetLeftoverSweep({
    required AppDatabase database,
    required this._keyStore,
    required this._mediaRoot,
    this._draftsRoot,
    this._temporaryDirectory,
    this._workDirectories = const <Directory>[],
  }) : _db = database;

  final AppDatabase _db;
  final KeyStore _keyStore;
  final Directory _mediaRoot;
  final Directory? _draftsRoot;
  final Future<Directory> Function()? _temporaryDirectory;
  final List<Directory> _workDirectories;

  Future<void> sweep() async {
    try {
      final DateTime? resetAt = await _resetInstant();
      if (resetAt == null) {
        return;
      }
      final bool everythingWent =
          await _sweepUnknownMedia(resetAt) &
          await _sweepFolder(
            Directory(p.join(_mediaRoot.path, mediaTmpSubdir)),
            resetAt,
          ) &
          await _sweepDrafts(resetAt) &
          await _sweepCaptureTemp(resetAt) &
          await _sweepWorkDirectories(resetAt) &
          await _wipeKeysWhileSyncIsOff();
      if (everythingWent) {
        await (_db.delete(
          _db.settings,
        )..where((t) => t.key.equals(resetLeftoversKey))).go();
      }
    } on Exception catch (error) {
      debugPrint('Reset leftovers could not be cleaned up: $error');
    }
  }

  Future<DateTime?> _resetInstant() async {
    final Setting? marker = await (_db.select(
      _db.settings,
    )..where((t) => t.key.equals(resetLeftoversKey))).getSingleOrNull();
    if (marker == null) {
      return null;
    }
    final DateTime? resetAt = DateTime.tryParse(marker.value);
    if (resetAt == null) {
      debugPrint('Reset leftover marker is unreadable; nothing was cleaned.');
    }
    return resetAt;
  }

  Future<bool> _sweepUnknownMedia(DateTime resetAt) async {
    final Directory blobs = Directory(p.join(_mediaRoot.path, blobsSubdir));
    if (!await blobs.exists()) {
      return true;
    }
    final Set<String> known = <String>{
      for (final MediaBlob blob in await _db.select(_db.mediaBlobs).get())
        blob.id,
    };
    final List<File> unknown = <File>[];
    await for (final FileSystemEntity entity in blobs.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }
      final String? id = idFromRelPath(
        p.relative(entity.path, from: _mediaRoot.path),
      );
      if (id != null && !known.contains(id)) {
        unknown.add(entity);
      }
    }
    return _deleteOlderThan(unknown, resetAt);
  }

  Future<bool> _sweepDrafts(DateTime resetAt) async {
    final Directory? draftsRoot = _draftsRoot;
    return draftsRoot == null ? true : _sweepFolder(draftsRoot, resetAt);
  }

  Future<bool> _sweepWorkDirectories(DateTime resetAt) async {
    var everythingWent = true;
    for (final Directory directory in _workDirectories) {
      everythingWent &= await _sweepFolder(directory, resetAt);
    }
    return everythingWent;
  }

  Future<bool> _sweepFolder(Directory folder, DateTime resetAt) async {
    if (!await folder.exists()) {
      return true;
    }
    final List<File> files = await folder
        .list(recursive: true, followLinks: false)
        .where((FileSystemEntity entity) => entity is File)
        .cast<File>()
        .toList();
    return _deleteOlderThan(files, resetAt);
  }

  Future<bool> _sweepCaptureTemp(DateTime resetAt) async {
    final Future<Directory> Function()? temporaryDirectory =
        _temporaryDirectory;
    if (temporaryDirectory == null) {
      return true;
    }
    final CaptureTempFiles found = await findCaptureTempFiles(
      await temporaryDirectory(),
    );
    final bool everythingWent = await _deleteOlderThan(found.files, resetAt);
    for (final Directory folder in found.pickerFolders) {
      await removeEmptyPickerFolder(folder);
    }
    return everythingWent;
  }

  Future<bool> _deleteOlderThan(List<File> files, DateTime resetAt) async {
    var everythingWent = true;
    for (final File file in files) {
      try {
        if (!(await file.lastModified()).isBefore(resetAt)) {
          continue;
        }
        await file.delete();
      } on FileSystemException {
        everythingWent = false;
      }
    }
    return everythingWent;
  }

  Future<bool> _wipeKeysWhileSyncIsOff() async {
    if (await readSyncState(_db, SyncStateKeys.syncEnabled) != null) {
      return true;
    }
    try {
      await _keyStore.wipe();
      return true;
    } on Exception catch (error) {
      debugPrint('Reset leftovers: the stored keys stay: $error');
      return false;
    }
  }
}
