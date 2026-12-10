import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../domain/services/media_store.dart';
import '../database/app_database.dart';
import '../drafts/draft_paths.dart';
import 'blob_paths.dart';
import 'blob_prefix.dart';
import 'media_reachability.dart';

class MediaGarbageCollector {
  MediaGarbageCollector({
    required AppDatabase database,
    required this._root,
    this._drafts,
  }) : _db = database;

  final AppDatabase _db;
  final Directory _root;
  final Directory? _drafts;

  Future<MediaCollection> collectGarbage() {
    return _db.transaction(() async {
      final reachable = await reachableMediaIds();
      final MediaCollection collected = await _sweepFiles(reachable);
      await _sweepRows(reachable);
      return collected;
    });
  }

  Future<Set<String>> reachableMediaIds() async {
    final Set<String> live = await liveJournalMediaIds(_db);
    final Set<String> drafted = await _draftReferencedMediaIds();
    final Set<String> referenced = <String>{...live, ...drafted};
    final List<MediaBlob> withPosters = await (_db.select(
      _db.mediaBlobs,
    )..where((t) => t.posterId.isNotNull())).get();
    return <String>{
      ...referenced,
      for (final MediaBlob blob in withPosters)
        if (referenced.contains(blob.id)) ?blob.posterId,
    };
  }

  Future<Set<String>> _draftReferencedMediaIds() async {
    final drafts = _drafts;
    if (drafts == null || !await drafts.exists()) {
      return const <String>{};
    }

    final prefixes = <String>{};
    await for (final entity in drafts.list(followLinks: false)) {
      if (entity is! File || p.extension(entity.path) != draftExtension) {
        continue;
      }
      try {
        prefixes.addAll(blobPrefixesIn(await entity.readAsString()));
      } on FileSystemException {
        continue;
      }
    }

    final ids = <String>{};
    for (final prefix in prefixes) {
      ids.addAll(await _idsWithPrefix(prefix));
    }
    return ids;
  }

  Future<List<String>> _idsWithPrefix(String prefix) async {
    final upper = blobPrefixUpperBound(prefix);
    final rows =
        await (_db.select(_db.mediaBlobs)..where(
              (t) => upper == null
                  ? t.id.isBiggerOrEqualValue(prefix)
                  : t.id.isBiggerOrEqualValue(prefix) &
                        t.id.isSmallerThanValue(upper),
            ))
            .get();
    return rows.map((row) => row.id).toList(growable: false);
  }

  Future<MediaCollection> _sweepFiles(Set<String> reachable) async {
    final blobsDir = Directory(p.join(_root.path, blobsSubdir));
    if (!await blobsDir.exists()) {
      return MediaCollection.none;
    }

    var collected = MediaCollection.none;

    final shardDirs = <Directory>{};
    await for (final entity in blobsDir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) {
        continue;
      }
      final id = idFromRelPath(p.relative(entity.path, from: _root.path));
      if (id != null && !reachable.contains(id)) {
        shardDirs.add(entity.parent);
        collected += await _bestEffortDeleteFile(entity);
      }
    }

    for (final shardDir in shardDirs) {
      await _bestEffortRemoveIfEmpty(shardDir);
    }
    return collected;
  }

  Future<MediaCollection> _bestEffortDeleteFile(File file) async {
    try {
      final int length = await file.length();
      await file.delete();
      return MediaCollection(files: 1, bytes: length);
    } on FileSystemException {
      return MediaCollection.none;
    }
  }

  Future<void> _bestEffortRemoveIfEmpty(Directory dir) async {
    try {
      final hasEntries = await dir.list().isEmpty.then((empty) => !empty);
      if (!hasEntries) {
        await dir.delete();
      }
    } on FileSystemException {
      return;
    }
  }

  Future<void> _sweepRows(Set<String> reachable) async {
    final rows = await _db.select(_db.mediaBlobs).get();
    final unreachable = <String>{
      for (final row in rows)
        if (!reachable.contains(row.id)) row.id,
    };
    if (unreachable.isEmpty) {
      return;
    }

    await _detachSoftDeletedReferences(unreachable);

    await (_db.delete(
      _db.mediaBlobs,
    )..where((t) => t.id.isIn(unreachable))).go();
  }

  Future<void> _detachSoftDeletedReferences(Set<String> unreachable) async {
    final staleEntries =
        await (_db.select(_db.entries)..where(
              (t) =>
                  t.deletedAt.isNotNull() &
                  (t.mediaId.isIn(unreachable) |
                      t.thumbnailMediaId.isIn(unreachable)),
            ))
            .get();
    for (final entry in staleEntries) {
      final clearMedia =
          entry.mediaId != null && unreachable.contains(entry.mediaId);
      final clearThumbnail =
          entry.thumbnailMediaId != null &&
          unreachable.contains(entry.thumbnailMediaId);
      if (!clearMedia && !clearThumbnail) {
        continue;
      }
      await (_db.update(
        _db.entries,
      )..where((t) => t.id.equals(entry.id))).write(
        EntriesCompanion(
          mediaId: clearMedia ? const Value(null) : const Value.absent(),
          thumbnailMediaId: clearThumbnail
              ? const Value(null)
              : const Value.absent(),
        ),
      );
    }

    await (_db.delete(_db.entryPhotos)
          ..where((t) => t.deletedAt.isNotNull() & t.mediaId.isIn(unreachable)))
        .go();
  }
}
