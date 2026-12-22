import 'package:field_notes/data/media/device_storage.dart';

const int lowSpaceMinutes = 10;
const int copiesWrittenPerRecordedByte = 2;

enum RecordingRate {
  voice(bytesPerSecond: 12 * 1024),
  video(bytesPerSecond: 512 * 1024);

  const RecordingRate({required this.bytesPerSecond});

  final int bytesPerSecond;

  int get bytesPerMinute => bytesPerSecond * Duration.secondsPerMinute;
}

sealed class RecordingSpace {
  const RecordingSpace();
}

final class LowSpace extends RecordingSpace {
  const LowSpace({required this.minutesLeft});

  final int minutesLeft;

  String get notice => 'Storage is nearly full. ${_minutesLeftText()}';

  String _minutesLeftText() => switch (minutesLeft) {
    0 => 'Less than a minute left.',
    1 => 'About 1 minute left.',
    _ => 'About $minutesLeft minutes left.',
  };

  @override
  bool operator ==(Object other) =>
      other is LowSpace && other.minutesLeft == minutesLeft;

  @override
  int get hashCode => minutesLeft.hashCode;
}

final class PauseForSpace extends RecordingSpace {
  const PauseForSpace();

  @override
  bool operator ==(Object other) => other is PauseForSpace;

  @override
  int get hashCode => (PauseForSpace).hashCode;
}

RecordingSpace? recordingSpace({
  required int? freeBytes,
  required int takeBytes,
  required int bytesPerMinute,
}) {
  if (freeBytes == null) {
    return null;
  }
  final int roomBytes = freeBytes - (takeBytes + storageReserveBytes);
  if (roomBytes <= 0) {
    return const PauseForSpace();
  }
  final int minutesLeft =
      roomBytes ~/ (copiesWrittenPerRecordedByte * bytesPerMinute);
  if (minutesLeft >= lowSpaceMinutes) {
    return null;
  }
  return LowSpace(minutesLeft: minutesLeft);
}
