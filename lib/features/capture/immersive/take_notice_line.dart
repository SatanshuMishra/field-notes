import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/capture/audio/hearing_status_line.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/core/quiet_watch.dart';
import 'package:field_notes/features/capture/core/take_watch.dart';
import 'package:material_ui/material_ui.dart';

import 'recorder_inks.dart';
import 'stage_phase.dart';

const String stillRecordingMessage = 'Still recording. Take your time.';
const String stillTherePrefix = 'Still there? Pausing in';
const String stillNoSoundPrefix = 'Still no sound. Pausing in';
const String pausedNothingHeardMessage = "Paused. We couldn't hear you.";
const String pausedMicrophoneStoppedMessage =
    'Paused. Your microphone stopped.';

const Key takeNoticeLineKey = ValueKey<String>('take-notice-line');

const double _sidebarStatusSize = 21;
const double _bottomBarStatusSize = 18;

final int _quietCountdownSeconds =
    (quietPauseAfter - quietCountdownFrom).inSeconds;
final int _microphoneCountdownSeconds =
    (microphoneFaultPauseAfter - microphoneFaultCountdownFrom).inSeconds;

String _clock(int seconds) =>
    '${seconds ~/ Duration.secondsPerMinute}:'
    '${(seconds % Duration.secondsPerMinute).toString().padLeft(2, '0')}';

String _deviceNameOn(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android ||
  TargetPlatform.iOS ||
  TargetPlatform.fuchsia => 'phone',
  TargetPlatform.macOS => 'Mac',
  TargetPlatform.windows || TargetPlatform.linux => 'PC',
};

String pauseReasonText(TakePauseReason reason, TargetPlatform platform) =>
    switch (reason) {
      TakePauseReason.nothingHeard => pausedNothingHeardMessage,
      TakePauseReason.microphoneStopped => pausedMicrophoneStoppedMessage,
      TakePauseReason.outOfSpace =>
        'Paused. This ${_deviceNameOn(platform)} is out of space.',
    };

String takeNoticeText(TakeNotice notice, TargetPlatform platform) =>
    switch (notice) {
      TakeQuietNote() => stillRecordingMessage,
      TakeQuietCountdown(:final int secondsLeft) =>
        '$stillTherePrefix ${_clock(secondsLeft)}',
      TakeMicrophoneWarning(:final MicrophoneHearing hearing) => _warningLine(
        hearing,
      ).message,
      TakeMicrophoneCountdown(:final int secondsLeft) =>
        '$stillNoSoundPrefix ${_clock(secondsLeft)}',
      TakeSpaceNotice(:final space) => space.notice,
      TakePaused(:final TakePauseReason reason) => pauseReasonText(
        reason,
        platform,
      ),
    };

String takeNoticeAnnouncement(TakeNotice notice, TargetPlatform platform) =>
    switch (notice) {
      TakeQuietCountdown() => takeNoticeText(
        TakeQuietCountdown(secondsLeft: _quietCountdownSeconds),
        platform,
      ),
      final TakeMicrophoneCountdown countdown => takeNoticeText(
        TakeMicrophoneCountdown(
          hearing: countdown.hearing,
          secondsLeft: _microphoneCountdownSeconds,
        ),
        platform,
      ),
      TakeQuietNote() ||
      TakeMicrophoneWarning() ||
      TakeSpaceNotice() ||
      TakePaused() => takeNoticeText(notice, platform),
    };

bool _isWarning(TakeNotice notice) => switch (notice) {
  TakeQuietNote() || TakeQuietCountdown() => false,
  TakeMicrophoneWarning() ||
  TakeMicrophoneCountdown() ||
  TakeSpaceNotice() => true,
  TakePaused(:final TakePauseReason reason) => switch (reason) {
    TakePauseReason.nothingHeard => false,
    TakePauseReason.microphoneStopped || TakePauseReason.outOfSpace => true,
  },
};

HearingLine _warningLine(MicrophoneHearing hearing) => switch (hearing) {
  MicrophoneHearing.unplugged => HearingLine.unplugged,
  MicrophoneHearing.lost => HearingLine.stopped,
  MicrophoneHearing.muted => HearingLine.muted,
  MicrophoneHearing.opening ||
  MicrophoneHearing.listening ||
  MicrophoneHearing.hearing => throw ArgumentError.value(
    hearing,
    'hearing',
    'is not a microphone fault',
  ),
};

StagePhase _phaseShowing(TakeNotice notice) => switch (notice) {
  TakePaused() => StagePhase.paused,
  TakeQuietNote() ||
  TakeQuietCountdown() ||
  TakeMicrophoneWarning() ||
  TakeMicrophoneCountdown() ||
  TakeSpaceNotice() => StagePhase.recording,
};

Widget? takeStatusStandIn({
  required TakeNotice? notice,
  required StagePhase phase,
  required Duration elapsed,
  required MicrophoneHearing hearing,
  required bool backDue,
}) {
  final TakeNotice? shown = notice != null && _phaseShowing(notice) == phase
      ? notice
      : null;
  final HearingLine? hearingLine = hearingLineFor(
    phase: phase,
    elapsed: elapsed,
    hearing: hearing,
    backDue: backDue,
  );
  return switch (shown) {
    TakeMicrophoneWarning(hearing: final MicrophoneHearing faulty) =>
      HearingStatusLine(line: _warningLine(faulty)),
    null => hearingLine == null ? null : HearingStatusLine(line: hearingLine),
    final TakeNotice other => TakeNoticeLine(notice: other),
  };
}

class TakeNoticeLine extends StatelessWidget {
  const TakeNoticeLine({
    super.key = takeNoticeLineKey,
    required this.notice,
    this.textAlign = TextAlign.center,
  });

  final TakeNotice notice;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final TargetPlatform platform = Theme.of(context).platform;
    final RecorderInks inks = RecorderInks.of(context);
    final Color ink = _isWarning(notice) ? inks.error : inks.status;
    final double size = stageLayoutOf(context) == ShellLayout.sidebar
        ? _sidebarStatusSize
        : _bottomBarStatusSize;
    return Semantics(
      container: true,
      liveRegion: true,
      label: takeNoticeAnnouncement(notice, platform),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: Text(
              takeNoticeText(notice, platform),
              textAlign: textAlign,
              style: TextStyle(
                fontFamily: TypographyTokens.accent,
                fontSize: size,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
