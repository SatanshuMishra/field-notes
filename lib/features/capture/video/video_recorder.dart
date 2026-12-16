import 'package:flutter/widgets.dart';

import 'package:field_notes/domain/services/capture_service.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';

const String cameraPermissionMessage =
    'Field Notes needs camera and microphone access to record video. Turn them '
    'on in your system settings and try again.';
const String videoStartMessage =
    'Could not start recording. Check your camera and try again.';
const String videoStartTimeoutMessage =
    'The camera did not respond. Make sure Field Notes has camera access in '
    'System Settings, then try again.';
const String videoStartTimeoutMessageWindows =
    'The camera did not respond. Make sure camera access is on in Settings > '
    'Privacy & security > Camera, then try again.';
const String videoPauseMessage =
    'Could not pause that recording. Check your camera and try again.';
const String videoStopMessage =
    'Could not finish that recording. Nothing was saved — please try again.';
const String videoJoinMessage =
    'Could not put the paused parts of this video together. Nothing is lost — '
    'press Keep to try again.';
const String videoLastPartMessage =
    'Could not finish the last part of this video. The earlier parts are kept '
    '— press Keep to save them.';
const String videoDeviceListMessage =
    'Could not find a camera. Connect one and try again.';
const String videoDeviceSwitchMessage =
    'Could not switch cameras. Try picking one again.';
const String videoReleaseMessage =
    'The camera did not shut down cleanly. Quit and reopen Field Notes if the '
    'camera light stays on.';

class VideoCaptureDevice {
  const VideoCaptureDevice({required this.id, required this.label});

  final String id;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is VideoCaptureDevice && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);

  @override
  String toString() => 'VideoCaptureDevice($id, $label)';
}

class VideoRecording {
  const VideoRecording({
    required this.media,
    required this.durationMs,
    this.thumbnail,
  });

  final CaptureMedia media;
  final int durationMs;
  final CaptureMedia? thumbnail;
}

class VideoRecorderException implements Exception {
  const VideoRecorderException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null
      ? 'VideoRecorderException: $message'
      : 'VideoRecorderException: $message ($cause)';
}

class VideoSegmentsKeptException extends VideoRecorderException {
  const VideoSegmentsKeptException(super.message, {super.cause});

  @override
  String toString() => cause == null
      ? 'VideoSegmentsKeptException: $message'
      : 'VideoSegmentsKeptException: $message ($cause)';
}

class ZoomRange {
  const ZoomRange(this.min, this.max);

  final double min;
  final double max;

  double clamp(double zoom) => zoom.clamp(min, max).toDouble();

  @override
  bool operator ==(Object other) =>
      other is ZoomRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);

  @override
  String toString() => 'ZoomRange($min, $max)';
}

abstract interface class CameraControls {
  double get zoom;

  Rect? previewRectIn(Size area);

  Future<ZoomRange?> zoomRange();

  Future<void> setZoom(double zoom);

  Future<void> focusAt(Offset point);
}

abstract interface class VideoRecorder {
  Duration get elapsed;

  Stream<double> get level;

  Stream<MicrophoneHearing> get hearing;

  MicrophoneHearing get hearingNow;

  bool get takeHeardSound;

  bool get supportsPause;

  Future<List<VideoCaptureDevice>> listDevices();

  Widget? openSession(String deviceId);

  Future<void> start();

  Future<void> pause();

  Future<void> resume();

  Future<VideoRecording> stop();

  Future<void> releaseSaved(VideoRecording recording);

  Future<void> cancel();

  Future<void> release();

  Future<void> dispose();
}
