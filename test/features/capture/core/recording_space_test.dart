import 'package:field_notes/data/media/device_storage.dart';
import 'package:field_notes/features/capture/core/recording_space.dart';
import 'package:flutter_test/flutter_test.dart';

const int _videoTakeBytes = 1000000000;
const int _videoBytesPerMinute = 30000000;

RecordingSpace? _spaceFor(int? freeBytes) => recordingSpace(
  freeBytes: freeBytes,
  takeBytes: _videoTakeBytes,
  bytesPerMinute: _videoBytesPerMinute,
);

void main() {
  test('the minutes left allow for saving the take', () {
    final RecordingSpace? roomy = _spaceFor(3000000000);
    final RecordingSpace? nearlyFull = _spaceFor(1850000000);
    final RecordingSpace? full = _spaceFor(1200000000);

    expect(roomy, isNull);
    expect(nearlyFull, isA<LowSpace>());
    expect(
      (nearlyFull! as LowSpace).notice,
      'Storage is nearly full. About 9 minutes left.',
    );
    expect(full, isA<PauseForSpace>());
  });

  test('unknown free space shows nothing', () {
    expect(_spaceFor(null), isNull);
  });

  test('the last minutes are counted down in words', () {
    const int minuteOfRoom = 2 * _videoBytesPerMinute;
    final int savedTakeBytes = _videoTakeBytes + storageReserveBytes;

    final RecordingSpace? oneMinute = _spaceFor(
      savedTakeBytes + minuteOfRoom + minuteOfRoom ~/ 2,
    );
    final RecordingSpace? underAMinute = _spaceFor(
      savedTakeBytes + minuteOfRoom ~/ 2,
    );
    final RecordingSpace? none = _spaceFor(savedTakeBytes);

    expect(
      (oneMinute! as LowSpace).notice,
      'Storage is nearly full. About 1 minute left.',
    );
    expect(
      (underAMinute! as LowSpace).notice,
      'Storage is nearly full. Less than a minute left.',
    );
    expect(none, isA<PauseForSpace>());
  });
}
