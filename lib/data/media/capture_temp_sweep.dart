import 'dart:io';

import 'package:path/path.dart' as p;

import '../../domain/services/media_store.dart';

final RegExp _captureFileName = RegExp(
  r'^(?:voice_.*\.m4a|video_thumb_.*\.jpg|output\.mp4|REC.*\.mp4|CAP.*\.jpg'
  r'|field-notes-export-.*\.zip)$',
);

final RegExp _pickerFolderName = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}'
  r'-[0-9a-fA-F]{12}$',
);

const Set<String> _imageExtensions = <String>{
  '.jpg',
  '.jpeg',
  '.png',
  '.gif',
  '.webp',
  '.heic',
  '.heif',
  '.bmp',
};

final class CaptureTempFiles {
  const CaptureTempFiles({required this.files, required this.pickerFolders});

  static const CaptureTempFiles none = CaptureTempFiles(
    files: <File>[],
    pickerFolders: <Directory>[],
  );

  final List<File> files;
  final List<Directory> pickerFolders;
}

Future<CaptureTempFiles> findCaptureTempFiles(Directory temporary) async {
  if (!await temporary.exists()) {
    return CaptureTempFiles.none;
  }
  final List<File> files = <File>[];
  final List<Directory> pickerFolders = <Directory>[];
  try {
    await for (final FileSystemEntity entity in temporary.list(
      followLinks: false,
    )) {
      final String name = p.basename(entity.path);
      if (entity is File && _captureFileName.hasMatch(name)) {
        files.add(entity);
      } else if (entity is Directory && _pickerFolderName.hasMatch(name)) {
        final List<File> copies = await _pickerCopies(entity);
        if (copies.isNotEmpty) {
          files.addAll(copies);
          pickerFolders.add(entity);
        }
      }
    }
  } on FileSystemException {
    return CaptureTempFiles(
      files: List<File>.unmodifiable(files),
      pickerFolders: List<Directory>.unmodifiable(pickerFolders),
    );
  }
  return CaptureTempFiles(
    files: List<File>.unmodifiable(files),
    pickerFolders: List<Directory>.unmodifiable(pickerFolders),
  );
}

Future<MediaCollection> sweepCaptureTemp(Directory temporary) async {
  final CaptureTempFiles found = await findCaptureTempFiles(temporary);
  var removed = MediaCollection.none;
  for (final File file in found.files) {
    removed += await _deleteFile(file);
  }
  for (final Directory folder in found.pickerFolders) {
    await removeEmptyPickerFolder(folder);
  }
  return removed;
}

Future<void> removeEmptyPickerFolder(Directory folder) async {
  try {
    await folder.delete();
  } on FileSystemException {
    return;
  }
}

Future<List<File>> _pickerCopies(Directory folder) async {
  final List<FileSystemEntity> entries;
  try {
    entries = await folder.list(followLinks: false).toList();
  } on FileSystemException {
    return const <File>[];
  }
  final List<File> images = <File>[
    for (final File file in entries.whereType<File>())
      if (_imageExtensions.contains(p.extension(file.path).toLowerCase())) file,
  ];
  if (images.isEmpty || images.length != entries.length) {
    return const <File>[];
  }
  return images;
}

Future<MediaCollection> _deleteFile(File file) async {
  try {
    final int length = await file.length();
    await file.delete();
    return MediaCollection(files: 1, bytes: length);
  } on FileSystemException {
    return MediaCollection.none;
  }
}
