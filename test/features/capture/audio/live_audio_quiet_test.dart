import 'package:fake_async/fake_async.dart';
import 'package:field_notes/domain/settings/input_profile.dart';
import 'package:field_notes/features/capture/audio/audio_inputs.dart';
import 'package:field_notes/features/capture/audio/live_audio_capture.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import 'live_audio_test_support.dart';

const MethodChannel _liveAudio = MethodChannel('field_notes/live_audio');
const Duration _chunkEvery = Duration(milliseconds: 20);
const int _samplesPerChunk = 960;
const Duration _step = Duration(milliseconds: 10);
const Duration _reportedWithin = Duration(seconds: 1);
const AudioInput _usb = AudioInput(id: 'usb-1', label: 'USB microphone');
const InputDevice _usbDevice = InputDevice(
  id: 'usb-1',
  label: 'USB microphone',
);
const InputDevice _builtIn = InputDevice(id: 'built-in', label: 'Built-in');

const Set<MicrophoneHearing> _faults = <MicrophoneHearing>{
  MicrophoneHearing.lost,
  MicrophoneHearing.unplugged,
  MicrophoneHearing.muted,
};

TestDefaultBinaryMessenger get _messenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

Uint8List _zeros() => silentPcm(_samplesPerChunk);

Uint8List _loud() => pcmAtDbfs(-20, samples: _samplesPerChunk);

class _Rig {
  _Rig(this.async, {bool writing = false}) {
    capture = LiveAudioCapture(
      recorderFactory: () {
        final FakeMicrophone microphone = FakeMicrophone(
          listedInputs: () => listed,
        );
        microphones.add(microphone);
        return microphone;
      },
      encoder: sound,
      chainRunner: passThroughChain,
      clock: () => async.elapsed,
    );
    capture.hearing.listen(heard.add);
    capture.start(
      input: _usb,
      profile: InputProfile.studio,
      volume: 100,
      path: 'take.m4a',
      armed: true,
    );
    async.flushMicrotasks();
    if (writing) {
      capture.beginWriting();
    }
  }

  final FakeAsync async;
  final FakeLiveAudio sound = FakeLiveAudio(writesFiles: false);
  final List<FakeMicrophone> microphones = <FakeMicrophone>[];
  final List<MicrophoneHearing> heard = <MicrophoneHearing>[];
  List<InputDevice> listed = const <InputDevice>[_builtIn, _usbDevice];
  late final LiveAudioCapture capture;

  MicrophoneHearing get now => capture.hearingNow;

  void feed(
    Duration span,
    Uint8List Function() chunk, {
    void Function(Duration fed)? each,
  }) {
    for (Duration fed = Duration.zero; fed < span; fed += _chunkEvery) {
      async.elapse(_chunkEvery);
      microphones.last.push(chunk());
      async.flushMicrotasks();
      each?.call(fed + _chunkEvery);
    }
  }

  Duration waitFor(MicrophoneHearing wanted, Duration limit) {
    final Duration from = async.elapsed;
    while (now != wanted && async.elapsed - from < limit) {
      async.elapse(_step);
    }
    return async.elapsed - from;
  }

  void close() {
    capture.dispose();
    async.flushMicrotasks();
  }
}

void _answerInputMuted(Object? Function(MethodCall call) answer) {
  _messenger.setMockMethodCallHandler(_liveAudio, (MethodCall call) async {
    if (call.method != 'inputMuted') {
      return null;
    }
    return answer(call);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() => _messenger.setMockMethodCallHandler(_liveAudio, null));

  test('digital silence while chunks arrive stays listening and never reopens the microphone', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      final List<MicrophoneHearing> eachSecond = <MicrophoneHearing>[];

      rig.feed(
        const Duration(seconds: 60),
        _zeros,
        each: (Duration fed) {
          if (fed.inMilliseconds % 1000 == 0) {
            eachSecond.add(rig.now);
          }
        },
      );

      expect(eachSecond, hasLength(60));
      expect(eachSecond, everyElement(MicrophoneHearing.listening));
      expect(rig.heard.where(_faults.contains), isEmpty);
      expect(rig.microphones, hasLength(1));
      rig.close();
    });
  });

  test('sound then any length of quiet stays hearing', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      final List<MicrophoneHearing> afterSound = <MicrophoneHearing>[];

      rig.feed(const Duration(seconds: 1), _loud);
      expect(rig.now, MicrophoneHearing.hearing);
      rig.feed(
        const Duration(minutes: 10),
        _zeros,
        each: (Duration fed) {
          if (fed.inMilliseconds % 1000 == 0) {
            afterSound.add(rig.now);
          }
        },
      );

      expect(afterSound, everyElement(MicrophoneHearing.hearing));
      expect(rig.now, MicrophoneHearing.hearing);
      expect(rig.microphones, hasLength(1));
      rig.close();
    });
  });

  test('a new take starts listening again until it hears sound', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(milliseconds: 200), _loud);
      expect(rig.now, MicrophoneHearing.hearing);

      rig.capture.beginWriting();
      expect(rig.now, MicrophoneHearing.listening);
      final List<MicrophoneHearing> throughZeros = <MicrophoneHearing>[];
      rig.feed(
        const Duration(seconds: 5),
        _zeros,
        each: (Duration _) => throughZeros.add(rig.now),
      );
      expect(throughZeros, everyElement(MicrophoneHearing.listening));

      rig.microphones.last.push(_loud());
      async.flushMicrotasks();
      expect(rig.now, MicrophoneHearing.hearing);
      rig.close();
    });
  });

  test(
    'chunks that stop with the input still listed report lost within a second',
    () {
      fakeAsync((FakeAsync async) {
        final _Rig rig = _Rig(async);
        rig.feed(const Duration(seconds: 1), _loud);

        final Duration waited = rig.waitFor(
          MicrophoneHearing.lost,
          const Duration(seconds: 2),
        );

        expect(rig.now, MicrophoneHearing.lost);
        expect(waited, lessThanOrEqualTo(_reportedWithin));
        rig.close();
      });
    },
  );

  test('chunks that stop with the input gone from the list report unplugged within a second', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 1), _zeros);

      rig.listed = const <InputDevice>[_builtIn];
      final Duration waited = rig.waitFor(
        MicrophoneHearing.unplugged,
        const Duration(seconds: 2),
      );

      expect(rig.now, MicrophoneHearing.unplugged);
      expect(waited, lessThanOrEqualTo(_reportedWithin));
      expect(rig.heard, isNot(contains(MicrophoneHearing.lost)));
      rig.close();
    });
  });

  test('sound returning after unplugged reports listening again', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async, writing: true);
      final Duration takeBegan = async.elapsed;
      rig.feed(const Duration(seconds: 1), _zeros);
      rig.listed = const <InputDevice>[_builtIn];
      rig.waitFor(MicrophoneHearing.unplugged, const Duration(seconds: 2));
      expect(rig.now, MicrophoneHearing.unplugged);

      rig.listed = const <InputDevice>[_builtIn, _usbDevice];
      final List<MicrophoneHearing> afterReturn = <MicrophoneHearing>[];
      rig.feed(
        _reportedWithin,
        _zeros,
        each: (Duration _) => afterReturn.add(rig.now),
      );

      expect(afterReturn.first, MicrophoneHearing.listening);
      expect(rig.now, MicrophoneHearing.listening);
      final Duration recorded = async.elapsed - takeBegan;
      LiveAudioTake? take;
      rig.capture.stop().then((LiveAudioTake kept) => take = kept);
      async.flushMicrotasks();
      expect(take, isNotNull);
      expect(
        (take!.durationMs - recorded.inMilliseconds).abs(),
        lessThanOrEqualTo(_chunkEvery.inMilliseconds * 2),
      );
      rig.close();
    });
  });

  test('a microphone that never sends a chunk reports lost, or unplugged when its input is gone', () {
    final Map<String, MicrophoneHearing> reported =
        <String, MicrophoneHearing>{};
    final Map<String, List<MicrophoneHearing>> heard =
        <String, List<MicrophoneHearing>>{};
    for (final (String case_, List<InputDevice> listed)
        in <(String, List<InputDevice>)>[
          ('listed', const <InputDevice>[_builtIn, _usbDevice]),
          ('gone', const <InputDevice>[_builtIn]),
        ]) {
      fakeAsync((FakeAsync async) {
        final _Rig rig = _Rig(async)..listed = listed;
        async.elapse(const Duration(seconds: 3));
        reported[case_] = rig.now;
        heard[case_] = List<MicrophoneHearing>.of(rig.heard);
        rig.close();
      });
    }

    expect(reported['listed'], MicrophoneHearing.lost);
    expect(reported['gone'], MicrophoneHearing.unplugged);
    expect(heard['listed'], isNot(contains(MicrophoneHearing.unplugged)));
    expect(heard['gone'], isNot(contains(MicrophoneHearing.lost)));
  });

  test(
    'the platform reporting the input muted reports muted within a second',
    () {
      final List<Object?> asked = <Object?>[];
      _answerInputMuted((MethodCall call) {
        asked.add(call.arguments);
        return (call.arguments as Map<Object?, Object?>)['deviceId'] == 'usb-1';
      });
      fakeAsync((FakeAsync async) {
        final _Rig rig = _Rig(async);
        final Duration zerosBegan = async.elapsed;
        Duration? mutedAt;
        rig.feed(
          const Duration(seconds: 2),
          _zeros,
          each: (Duration _) {
            if (rig.now == MicrophoneHearing.muted) {
              mutedAt ??= async.elapsed;
            }
          },
        );

        expect(rig.now, MicrophoneHearing.muted);
        expect(mutedAt, isNotNull);
        expect(mutedAt! - zerosBegan, lessThanOrEqualTo(_reportedWithin));
        expect(asked, contains(equals(<String, Object?>{'deviceId': 'usb-1'})));
        rig.close();
      });
    },
  );

  test('the platform reporting the input not muted keeps listening', () {
    fakeAsync((FakeAsync async) {
      final List<Duration> askedAt = <Duration>[];
      _answerInputMuted((MethodCall call) {
        askedAt.add(async.elapsed);
        return false;
      });
      final _Rig rig = _Rig(async);
      final List<MicrophoneHearing> eachChunk = <MicrophoneHearing>[];

      rig.feed(
        const Duration(seconds: 60),
        _zeros,
        each: (Duration _) => eachChunk.add(rig.now),
      );

      expect(eachChunk, everyElement(MicrophoneHearing.listening));
      expect(askedAt, isNotEmpty);
      for (int ask = 1; ask < askedAt.length; ask += 1) {
        expect(
          askedAt[ask] - askedAt[ask - 1],
          greaterThanOrEqualTo(const Duration(milliseconds: 500)),
        );
      }
      rig.close();
    });
  });

  test('a platform without inputMuted keeps listening', () {
    _answerInputMuted(
      (MethodCall call) => throw MissingPluginException('no inputMuted'),
    );
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      final List<MicrophoneHearing> eachChunk = <MicrophoneHearing>[];

      rig.feed(
        const Duration(seconds: 10),
        _zeros,
        each: (Duration _) => eachChunk.add(rig.now),
      );

      expect(eachChunk, everyElement(MicrophoneHearing.listening));
      expect(rig.heard.where(_faults.contains), isEmpty);
      rig.close();
    });
  });

  test('sound arriving while muted reports hearing', () {
    _answerInputMuted((MethodCall call) => true);
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 2), _zeros);
      expect(rig.now, MicrophoneHearing.muted);

      rig.microphones.last.push(_loud());
      async.flushMicrotasks();

      expect(rig.now, MicrophoneHearing.hearing);
      rig.close();
    });
  });

  test('a take forgets sound heard while warm before it begins writing', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 2), _loud);
      expect(rig.now, MicrophoneHearing.hearing);

      rig.feed(const Duration(milliseconds: 300), _zeros);
      rig.capture.beginWriting();
      rig.feed(const Duration(seconds: 20), _zeros);

      expect(rig.capture.takeHeardSound, isFalse);
      rig.close();
    });
  });

  test('a take keeps sound heard after it begins writing', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 2), _loud);

      rig.capture.beginWriting();
      rig.feed(const Duration(seconds: 1), _zeros);
      rig.feed(const Duration(milliseconds: 200), _loud);
      rig.feed(const Duration(seconds: 20), _zeros);

      expect(rig.capture.takeHeardSound, isTrue);
      rig.close();
    });
  });

  test('a take that begins writing right after warm sound and hears none reports none', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 2), _loud);

      rig.capture.beginWriting();
      rig.feed(const Duration(seconds: 20), _zeros);

      expect(rig.capture.takeHeardSound, isFalse);
      rig.close();
    });
  });

  test(
    'a take that begins writing while muted after warm sound heard no sound',
    () {
      _answerInputMuted((MethodCall call) => true);
      fakeAsync((FakeAsync async) {
        final _Rig rig = _Rig(async);
        rig.feed(const Duration(seconds: 2), _loud);
        rig.feed(const Duration(milliseconds: 540), _zeros);
        expect(rig.now, MicrophoneHearing.muted);

        rig.capture.beginWriting();
        rig.feed(const Duration(seconds: 20), _zeros);

        expect(rig.now, MicrophoneHearing.muted);
        expect(rig.capture.takeHeardSound, isFalse);
        rig.close();
      });
    },
  );

  test('a take that begins writing after its sound stopped heard no sound', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async);
      rig.feed(const Duration(seconds: 2), _loud);
      rig.waitFor(MicrophoneHearing.lost, _reportedWithin);
      expect(rig.now, MicrophoneHearing.lost);

      rig.capture.beginWriting();
      async.elapse(const Duration(seconds: 20));
      async.flushMicrotasks();

      expect(rig.capture.takeHeardSound, isFalse);
      rig.close();
    });
  });

  test('a take that heard sound and was then muted still heard sound', () {
    _answerInputMuted((MethodCall call) => true);
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async, writing: true);
      rig.feed(const Duration(seconds: 2), _loud);
      rig.feed(const Duration(seconds: 20), _zeros);

      expect(rig.now, MicrophoneHearing.muted);
      expect(rig.capture.takeHeardSound, isTrue);
      rig.close();
    });
  });

  test('a new take starts with no sound heard', () {
    fakeAsync((FakeAsync async) {
      final _Rig rig = _Rig(async, writing: true);
      rig.feed(const Duration(seconds: 1), _loud);
      expect(rig.capture.takeHeardSound, isTrue);

      rig.capture.start(
        input: _usb,
        profile: InputProfile.studio,
        volume: 100,
        path: 'next.m4a',
      );

      expect(rig.capture.takeHeardSound, isFalse);
      rig.close();
    });
  });
}
