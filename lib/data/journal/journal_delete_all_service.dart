import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/services/delete_all_service.dart';
import '../database/app_database.dart' as db;
import '../media/blob_paths.dart';
import '../media/capture_temp_sweep.dart';

const String mediaTmpSubdir = '.tmp';

class DeleteAllException implements Exception {
  const DeleteAllException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null
      ? 'DeleteAllException: $message'
      : 'DeleteAllException: $message ($cause)';
}

final class FolderDeletion {
  const FolderDeletion({required this.deletedFiles, required this.leftBehind});

  static const FolderDeletion nothing = FolderDeletion(
    deletedFiles: 0,
    leftBehind: false,
  );

  final int deletedFiles;
  final bool leftBehind;

  FolderDeletion operator +(FolderDeletion other) => FolderDeletion(
    deletedFiles: deletedFiles + other.deletedFiles,
    leftBehind: leftBehind || other.leftBehind,
  );
}

Future<FolderDeletion> deleteFolderBestEffort(Directory folder) async {
  if (!await folder.exists()) {
    return FolderDeletion.nothing;
  }
  final List<FileSystemEntity> contents;
  try {
    contents = await folder.list(recursive: true, followLinks: false).toList();
  } on FileSystemException {
    return const FolderDeletion(deletedFiles: 0, leftBehind: true);
  }
  var deletedFiles = 0;
  for (final FileSystemEntity entity in contents) {
    if (entity is Directory) {
      continue;
    }
    try {
      await entity.delete();
      if (entity is File) {
        deletedFiles++;
      }
    } on FileSystemException {
      continue;
    }
  }
  final List<Directory> folders = <Directory>[
    for (final FileSystemEntity entity in contents)
      if (entity is Directory) entity,
  ]..sort((Directory a, Directory b) => b.path.length.compareTo(a.path.length));
  for (final Directory inner in <Directory>[...folders, folder]) {
    try {
      await inner.delete();
    } on FileSystemException {
      continue;
    }
  }
  return FolderDeletion(
    deletedFiles: deletedFiles,
    leftBehind: await folder.exists(),
  );
}

class JournalDeleteAllService implements DeleteAllService {
  JournalDeleteAllService({
    required db.AppDatabase database,
    required this._mediaRoot,
    this._draftsRoot,
    this._temporaryDirectory,
  }) : _db = database;

  final db.AppDatabase _db;
  final Directory _mediaRoot;
  final Directory? _draftsRoot;
  final Future<Directory> Function()? _temporaryDirectory;

  @override
  Future<DeleteAllResult> deleteAll({AlongsideDeleteAll? alongside}) async {
    final ({int photos, int entries, int days, int blobs}) counts;
    try {
      counts = await _db.transaction(() async {
        final photos = await _db.delete(_db.entryPhotos).go();
        final entries = await _db.delete(_db.entries).go();
        final days = await _db.delete(_db.days).go();
        final blobs = await _db.delete(_db.mediaBlobs).go();
        await alongside?.call();
        return (photos: photos, entries: entries, days: days, blobs: blobs);
      });
    } catch (error) {
      throw DeleteAllException('failed to delete all journal data', error);
    }

    final FolderDeletion files =
        await deleteFolderBestEffort(
          Directory(p.join(_mediaRoot.path, blobsSubdir)),
        ) +
        await deleteFolderBestEffort(
          Directory(p.join(_mediaRoot.path, mediaTmpSubdir)),
        ) +
        await _wipeDrafts() +
        await _sweepCaptureTemp();

    return DeleteAllResult(
      deletedDays: counts.days,
      deletedEntries: counts.entries,
      deletedPhotos: counts.photos,
      deletedMediaBlobs: counts.blobs,
      deletedFiles: files.deletedFiles,
      leftFilesBehind: files.leftBehind,
    );
  }

  Future<FolderDeletion> _wipeDrafts() async {
    final Directory? draftsRoot = _draftsRoot;
    return draftsRoot == null
        ? FolderDeletion.nothing
        : deleteFolderBestEffort(draftsRoot);
  }

  Future<FolderDeletion> _sweepCaptureTemp() async {
    final Future<Directory> Function()? temporaryDirectory =
        _temporaryDirectory;
    if (temporaryDirectory == null) {
      return FolderDeletion.nothing;
    }
    final Directory temporary;
    try {
      temporary = await temporaryDirectory();
    } on Exception {
      return const FolderDeletion(deletedFiles: 0, leftBehind: true);
    }
    try {
      final int swept = (await sweepCaptureTemp(temporary)).files;
      final bool left = (await findCaptureTempFiles(temporary))
          .files
          .isNotEmpty;
      return FolderDeletion(deletedFiles: swept, leftBehind: left);
    } on FileSystemException {
      return const FolderDeletion(deletedFiles: 0, leftBehind: true);
    }
  }
}
