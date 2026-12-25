import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:field_notes/app/theme/app_theme.dart';
import 'package:field_notes/data/media/device_storage.dart';
import 'package:field_notes/features/capture/audio/hearing_status_line.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/recording_space.dart';
import 'package:field_notes/features/capture/core/take_watch.dart';
import 'package:field_notes/features/capture/immersive/stage_phase.dart';
import 'package:field_notes/features/capture/immersive/take_notice_line.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const Duration _second = Duration(seconds: 1);
const int _plentyOfSpace = 1 << 40;
const int _bytesPerMinute = 12 * 1024 * 60;

Duration _at(int minutes, [int seconds = 0]) =>
    Duration(minutes: minutes, seconds: seconds);

final class _FreeSpace implements DeviceStorage {
  _FreeSpace(this.bytes);

  int? bytes;

  @override
  Future<int?> freeBytes(Directory near) async => bytes;
}

final class _Take {
  _Take({required this.storage, required Directory folder}) {
    watch = TakeWatch(
      elapsed: () => elapsed,
      levels: levels.stream,
      hearing: hearing.stream,
      storage: storage,
      takeFolder: folder,
      bytesPerMinute: _bytesPerMinute,
      pauseTake: _pausedByWatch,
    );
    watch.notice.addListener(() => noticesSeen.add(watch.notice.value));
  }

  final _FreeSpace storage;
  final StreamController<double> levels = StreamController<double>.broadcast();
  final StreamController<MicrophoneHearing> hearing =
      StreamController<MicrophoneHearing>.broadcast();
  final ValueNotifier<StagePhase> phase = ValueNotifier<StagePhase>(
    StagePhase.idle,
  );
  final ValueNotifier<MicrophoneHearing> hearingNow =
      ValueNotifier<MicrophoneHearing>(MicrophoneHearing.listening);
  final List<TakeNotice?> noticesSeen = <TakeNotice?>[];
  late final TakeWatch watch;
  Duration elapsed = Duration.zero;
  int pausesAsked = 0;

  void _pausedByWatch() {
    pausesAsked += 1;
    phase.value = StagePhase.paused;
  }

  void start() {
    phase.value = StagePhase.recording;
    watch.start(hearingNow: hearingNow.value);
  }

  void pauseByHand() {
    phase.value = StagePhase.paused;
    watch.pause();
  }

  void resume() {
    phase.value = StagePhase.recording;
    watch.resume();
  }

  void hear(MicrophoneHearing next) {
    hearingNow.value = next;
    hearing.add(next);
  }

  void stepOneSecond() {
    if (phase.value == StagePhase.recording) {
      elapsed += _second;
      levels.add(0);
    }
  }

  Future<void> close() async {
    watch.dispose();
    phase.dispose();
    hearingNow.dispose();
    await levels.close();
    await hearing.close();
  }
}

Directory _takeFolder() => Directory.systemTemp.createTempSync('take_watch_');

void _recordFor(FakeAsync async, _Take take, Duration span) {
  for (int second = 0; second < span.inSeconds; second++) {
    take.stepOneSecond();
    async.flushMicrotasks();
    take.watch.tick();
    async.flushMicrotasks();
  }
}

Future<void> _recordOnScreen(
  WidgetTester tester,
  _Take take,
  Duration span, {
  void Function()? eachSecond,
}) async {
  for (int second = 0; second < span.inSeconds; second++) {
    take.stepOneSecond();
    await tester.pump();
    take.watch.tick();
    await tester.pump();
    eachSecond?.call();
  }
}

Future<void> _pumpStatusLine(WidgetTester tester, _Take take) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: fieldNotesTheme(),
      home: Scaffold(
        body: Center(
          child: ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              take.watch.notice,
              take.phase,
              take.hearingNow,
            ]),
            builder: (BuildContext context, Widget? _) =>
                takeStatusStandIn(
                  notice: take.watch.notice.value,
                  phase: take.phase.value,
                  elapsed: take.elapsed,
                  hearing: take.hearingNow.value,
                  backDue: false,
                ) ??
                const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
}

void main() {
  test('the most urgent notice shows first', () {
    final Directory folder = _takeFolder();
    addTearDown(() => folder.deleteSync(recursive: true));
    fakeAsync((FakeAsync async) {
      final _Take take = _Take(
        storage: _FreeSpace(_plentyOfSpace),
        folder: folder,
      );
      take.start();
      _recordFor(async, take, _at(5));

      expect(take.watch.notice.value, const TakeQuietNote());

      take.hear(MicrophoneHearing.unplugged);
      async.flushMicrotasks();

      expect(
        take.watch.notice.value,
        const TakeMicrophoneWarning(hearing: MicrophoneHearing.unplugged),
      );

      take.storage.bytes = storageReserveBytes + _bytesPerMinute * 6;
      _recordFor(async, take, _at(0, 30));

      expect(
        take.watch.notice.value,
        const TakeSpaceNotice(space: LowSpace(minutesLeft: 0)),
      );
      expect(take.noticesSeen, const <TakeNotice?>[
        TakeQuietNote(),
        TakeMicrophoneWarning(hearing: MicrophoneHearing.unplugged),
        TakeSpaceNotice(space: LowSpace(minutesLeft: 0)),
      ]);
      expect(take.pausesAsked, 0);
      unawaited(take.close());
      async.flushMicrotasks();
    });
  });

  testWidgets('a take is paused once and says why', (
    WidgetTester tester,
  ) async {
    final Directory folder = _takeFolder();
    addTearDown(() => folder.deleteSync(recursive: true));

    final _Take quietTake = _Take(
      storage: _FreeSpace(_plentyOfSpace),
      folder: folder,
    );
    await _pumpStatusLine(tester, quietTake);
    quietTake.start();
    await _recordOnScreen(tester, quietTake, _at(10, 30));

    expect(quietTake.pausesAsked, 1);
    expect(quietTake.elapsed, _at(10));
    expect(find.text("Paused. We couldn't hear you."), findsOneWidget);
    await quietTake.close();

    final _Take unpluggedTake = _Take(
      storage: _FreeSpace(_plentyOfSpace),
      folder: folder,
    );
    await _pumpStatusLine(tester, unpluggedTake);
    unpluggedTake.start();
    unpluggedTake.hear(MicrophoneHearing.unplugged);
    await tester.pump();
    await _recordOnScreen(tester, unpluggedTake, _at(2, 30));

    expect(unpluggedTake.pausesAsked, 1);
    expect(unpluggedTake.elapsed, _at(2));
    expect(unpluggedTake.hearingNow.value, MicrophoneHearing.unplugged);
    expect(find.text('Paused. Your microphone stopped.'), findsOneWidget);
    expect(find.text(unpluggedMessage), findsNothing);
    await unpluggedTake.close();

    final _Take fullTake = _Take(
      storage: _FreeSpace(storageReserveBytes ~/ 2),
      folder: folder,
    );
    await _pumpStatusLine(tester, fullTake);
    fullTake.start();
    await tester.pump();
    await _recordOnScreen(tester, fullTake, _at(0, 30));

    expect(fullTake.pausesAsked, 1);
    expect(fullTake.elapsed, Duration.zero);
    expect(find.text('Paused. This phone is out of space.'), findsOneWidget);
    await fullTake.close();
  });

  test('pausing by hand or finishing ends the watch', () {
    final Directory folder = _takeFolder();
    addTearDown(() => folder.deleteSync(recursive: true));
    fakeAsync((FakeAsync async) {
      final _Take take = _Take(
        storage: _FreeSpace(_plentyOfSpace),
        folder: folder,
      );
      take.start();
      _recordFor(async, take, _at(9, 30));

      expect(
        take.watch.notice.value,
        const TakeQuietCountdown(secondsLeft: 30),
      );

      take.pauseByHand();
      async.flushMicrotasks();

      expect(take.watch.notice.value, isNull);

      _recordFor(async, take, _at(5));
      async.elapse(_at(30));

      expect(take.watch.notice.value, isNull);

      take.resume();
      _recordFor(async, take, _at(4, 59));

      expect(take.watch.notice.value, isNull);

      _recordFor(async, take, _second);

      expect(take.watch.notice.value, const TakeQuietNote());
      expect(take.elapsed, _at(14, 30));

      take.watch.finish();
      async.flushMicrotasks();

      expect(take.watch.notice.value, isNull);
      expect(take.levels.hasListener, isFalse);
      expect(take.hearing.hasListener, isFalse);
      expect(async.pendingTimers, isEmpty);
      expect(async.microtaskCount, 0);
      expect(take.pausesAsked, 0);
      unawaited(take.close());
      async.flushMicrotasks();
    });
  });

  testWidgets('a notice is read out once', (WidgetTester tester) async {
    final SemanticsHandle screenReader = tester.ensureSemantics();
    final Directory folder = _takeFolder();
    addTearDown(() => folder.deleteSync(recursive: true));
    final _Take take = _Take(
      storage: _FreeSpace(_plentyOfSpace),
      folder: folder,
    );
    await _pumpStatusLine(tester, take);
    final List<String> announced = <String>[];
    String? readOut;

    void listenToLiveRegion() {
      final Finder line = find.byKey(takeNoticeLineKey);
      if (line.evaluate().isEmpty) {
        readOut = null;
        return;
      }
      final SemanticsNode node = tester.getSemantics(line);
      expect(node, isSemantics(isLiveRegion: true));
      if (node.label != readOut) {
        readOut = node.label;
        announced.add(node.label);
      }
    }

    take.start();
    await _recordOnScreen(
      tester,
      take,
      _at(9, 15),
      eachSecond: listenToLiveRegion,
    );

    expect(find.text('Still there? Pausing in 0:45'), findsOneWidget);
    expect(readOut, 'Still there? Pausing in 1:00');

    await _recordOnScreen(
      tester,
      take,
      _at(0, 44),
      eachSecond: listenToLiveRegion,
    );

    expect(find.text('Still there? Pausing in 0:01'), findsOneWidget);
    expect(announced, const <String>[
      'Still recording. Take your time.',
      'Still recording. Take your time.',
      'Still there? Pausing in 1:00',
    ]);
    await take.close();
    screenReader.dispose();
  });
}
