import 'dart:async';

import 'package:field_notes/domain/services/sound_service.dart';

const Duration pageTurnMinimumGap = Duration(milliseconds: 300);

class PageTurnCue {
  PageTurnCue({required this._sound, required this._elapsed});

  final SoundService _sound;
  final Duration Function() _elapsed;
  Duration? _lastPlayedAt;

  void turn() {
    final Duration now = _elapsed();
    final Duration? lastPlayedAt = _lastPlayedAt;
    if (lastPlayedAt != null && now - lastPlayedAt < pageTurnMinimumGap) {
      return;
    }
    _lastPlayedAt = now;
    unawaited(_sound.play(SoundCue.pageTurn));
  }
}
