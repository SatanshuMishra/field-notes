import 'dart:io';

import 'package:camera_macos/camera_macos.dart';
import 'package:field_notes/features/capture/platform/camera_video_recorder.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../audio/live_audio_test_support.dart';
import 'video_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late List<MethodCall> startRequests;

  setUp(() {
    root = Directory.systemTemp.createTempSync('mac_video_no_limit_');
    startRequests = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraMacosChannel, (MethodCall call) async {
          switch (call.method) {
            case 'startRecording':
              startRequests.add(call);
              return <String, Object?>{'started': true, 'error': null};
            case 'stopRecording':
              final Directory folder = Directory(p.join(root.path, 'camera'))
                ..createSync(recursive: true);
              final String movie = p.join(folder.path, 'take.mp4');
              File(movie).writeAsBytesSync(const <int>[0, 0, 0, 24]);
              return <String, Object?>{'url': movie, 'videoData': null};
            case 'destroy':
              return true;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(cameraMacosChannel, null);
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('the Mac camera is given no time limit', () async {
    final FakeLiveAudio liveAudio = FakeLiveAudio();
    final CameraMacosVideoRecorder recorder = CameraMacosVideoRecorder(
      temporaryDirectory: () async => Directory(p.join(root.path, 'tmp')),
      controller: CameraMacOSController(
        CameraMacOSArguments(size: const Size(1280, 720)),
      ),
      microphonePermission: () async => true,
      encoder: liveAudio,
      audioJoiner: liveAudio,
      audioRecorderFactory: FakeMicrophone.new,
      chainRunner: passThroughChain,
    );
    recorder.openSession('cam-0');

    await recorder.start();
    await sendMacMovieStart();

    expect(startRequests, hasLength(1));
    final Map<Object?, Object?> request =
        startRequests.single.arguments as Map<Object?, Object?>;
    expect(request['maxVideoDuration'], isNull);

    await recorder.releaseSaved(await recorder.stop());
  });
}
