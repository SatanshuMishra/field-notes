import 'dart:async';

enum MicrophoneHearing {
  opening,
  listening,
  hearing,
  lost,
  unplugged,
  muted;

  bool get isFault => switch (this) {
    MicrophoneHearing.lost ||
    MicrophoneHearing.unplugged ||
    MicrophoneHearing.muted => true,
    MicrophoneHearing.opening ||
    MicrophoneHearing.listening ||
    MicrophoneHearing.hearing => false,
  };

  bool get isOpen => switch (this) {
    MicrophoneHearing.listening || MicrophoneHearing.hearing => true,
    MicrophoneHearing.opening ||
    MicrophoneHearing.lost ||
    MicrophoneHearing.unplugged ||
    MicrophoneHearing.muted => false,
  };
}

class TakeHearingLatch {
  StreamSubscription<MicrophoneHearing>? _feed;
  bool _heard = false;

  bool get heard => _heard;

  void follow(
    Stream<MicrophoneHearing> hearing,
    MicrophoneHearing Function() hearingNow,
  ) {
    unawaited(_feed?.cancel());
    _heard = hearingNow() == MicrophoneHearing.hearing;
    _feed = hearing.listen((MicrophoneHearing next) {
      _heard = switch (next) {
        MicrophoneHearing.hearing => true,
        MicrophoneHearing.listening => false,
        MicrophoneHearing.opening ||
        MicrophoneHearing.lost ||
        MicrophoneHearing.unplugged ||
        MicrophoneHearing.muted => _heard,
      };
    });
  }

  void dispose() {
    unawaited(_feed?.cancel());
    _feed = null;
  }
}
