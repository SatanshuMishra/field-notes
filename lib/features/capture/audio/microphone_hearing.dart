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
