typedef AlongsideDeleteAll = Future<void> Function();

abstract interface class DeleteAllService {
  Future<DeleteAllResult> deleteAll({AlongsideDeleteAll? alongside});
}

class DeleteAllResult {
  const DeleteAllResult({
    required this.deletedDays,
    required this.deletedEntries,
    required this.deletedPhotos,
    required this.deletedMediaBlobs,
    required this.deletedFiles,
    this.leftFilesBehind = false,
  });

  final int deletedDays;
  final int deletedEntries;
  final int deletedPhotos;
  final int deletedMediaBlobs;
  final int deletedFiles;
  final bool leftFilesBehind;
}
