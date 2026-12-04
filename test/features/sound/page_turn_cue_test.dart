import 'package:field_notes/features/sound/gated_sound_service.dart';
import 'package:field_notes/features/sound/page_turn_cue.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_sound_player.dart';

final class _SteppedClock {
  _SteppedClock(List<int> milliseconds)
    : _readings = milliseconds
          .map((int value) => Duration(milliseconds: value))
          .iterator;

  final Iterator<Duration> _readings;

  Duration read() {
    if (!_readings.moveNext()) {
      throw StateError('the clock was read more often than the test planned');
    }
    return _readings.current;
  }
}

PageTurnCue _cueOver(
  FakeSoundPlayer player, {
  required bool soundOn,
  required List<int> milliseconds,
}) {
  return PageTurnCue(
    sound: GatedSoundService(player: player, isEnabled: () => soundOn),
    elapsed: _SteppedClock(milliseconds).read,
  );
}

Future<void> _turn(PageTurnCue cue, int times) async {
  for (int turn = 0; turn < times; turn++) {
    cue.turn();
  }
  await pumpEventQueue();
}

void main() {
  test('turns closer than 0.3 seconds play one page turn', () async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    final PageTurnCue cue = _cueOver(
      player,
      soundOn: true,
      milliseconds: <int>[0, 299],
    );

    await _turn(cue, 2);

    expect(player.played, <String>['sounds/page_turn.wav']);
  });

  test('turns 0.3 seconds apart each play', () async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    final PageTurnCue cue = _cueOver(
      player,
      soundOn: true,
      milliseconds: <int>[0, 300, 600],
    );

    await _turn(cue, 3);

    expect(player.played, <String>[
      'sounds/page_turn.wav',
      'sounds/page_turn.wav',
      'sounds/page_turn.wav',
    ]);
  });

  test('a skipped turn does not move the window', () async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    final PageTurnCue cue = _cueOver(
      player,
      soundOn: true,
      milliseconds: <int>[0, 200, 300],
    );

    await _turn(cue, 3);

    expect(player.played, <String>[
      'sounds/page_turn.wav',
      'sounds/page_turn.wav',
    ]);
  });

  test('with sound off a turn plays nothing', () async {
    final FakeSoundPlayer player = FakeSoundPlayer();
    final PageTurnCue cue = _cueOver(
      player,
      soundOn: false,
      milliseconds: <int>[0],
    );

    await _turn(cue, 1);

    expect(player.played, isEmpty);
  });
}
