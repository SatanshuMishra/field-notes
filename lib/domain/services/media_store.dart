import 'dart:io';

import '../models/media_blob.dart';
import '../models/media_kind.dart';

final class MediaCollection {
  const MediaCollection({required this.files, required this.bytes});

  static const MediaCollection none = MediaCollection(files: 0, bytes: 0);

  final int files;
  final int bytes;

  MediaCollection operator +(MediaCollection other) =>
      MediaCollection(files: files + other.files, bytes: bytes + other.bytes);

  @override
  bool operator ==(Object other) =>
      other is MediaCollection && other.files == files && other.bytes == bytes;

  @override
  int get hashCode => Object.hash(files, bytes);

  @override
  String toString() => 'MediaCollection(files: $files, bytes: $bytes)';
}

abstract interface class MediaStore {
  Future<MediaBlob> putBytes({
    required List<int> bytes,
    required String mime,
    required MediaKind kind,
    int? width,
    int? height,
    int? durationMs,
  });

  Future<MediaBlob> putFile({
    required File source,
    required String mime,
    required MediaKind kind,
    int? width,
    int? height,
    int? durationMs,
  });

  Future<MediaBlob?> blobById(String id);

  Future<MediaBlob?> blobByPrefix(String prefix);

  Future<String> uniquePrefixFor(String id);

  String absolutePath(MediaBlob blob);

  Future<MediaCollection> collectGarbage();
}
