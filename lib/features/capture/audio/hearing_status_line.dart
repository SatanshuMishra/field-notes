import 'dart:async';

import 'package:field_notes/app/shell/shell_layout.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/features/capture/audio/microphone_glyph.dart';
import 'package:field_notes/features/capture/audio/microphone_hearing.dart';
import 'package:field_notes/features/capture/immersive/recorder_inks.dart';
import 'package:field_notes/features/capture/immersive/stage_phase.dart';
import 'package:flutter/widgets.dart';

const String nothingHeardMessage =
    'Nothing heard yet. Take your time, or check your input';
const String unpluggedMessage =
    'Your microphone was unplugged. Everything so far is safe. Choose another';
const String soundStoppedMessage =
    'Your microphone stopped. Everything so far is safe. Choose another';
const String mutedMessage = 'Your microphone is muted. Unmute it to carry on';
const String soundBackMessage = 'It’s back. Carry on.';
const String noSoundMessage =
    'No sound came through in this one. Check your input';

const Duration nothingHeardAfter = Duration(seconds: 15);
const Duration soundBackFor = Duration(seconds: 3);

const Key hearingStatusLineKey = ValueKey<String>('hearing-status-line');
const Key hearingPointerKey = ValueKey<String>('hearing-pointer');

const double _sidebarStatusSize = 21;
const double _bottomBarStatusSize = 18;
const double _glyphGap = 8;
const double _pointerSize = 14;
const double _pointerStroke = 1.8;

enum HearingLine {
  nothingHeard(nothingHeardMessage, accent: false, pointsToInput: true),
  unplugged(unpluggedMessage, accent: true, pointsToInput: true),
  stopped(soundStoppedMessage, accent: true, pointsToInput: true),
  muted(mutedMessage, accent: true, pointsToInput: false),
  back(soundBackMessage, accent: false, pointsToInput: false),
  noSound(noSoundMessage, accent: true, pointsToInput: true);

  const HearingLine(
    this.message, {
    required this.accent,
    required this.pointsToInput,
  });

  final String message;
  final bool accent;
  final bool pointsToInput;

  Color inkIn(RecorderInks inks) => accent ? inks.error : inks.status;
}

bool _showsHearing(StagePhase phase) => switch (phase) {
  StagePhase.idle ||
  StagePhase.breathing ||
  StagePhase.recording ||
  StagePhase.paused => true,
  StagePhase.saving || StagePhase.kept => false,
};

HearingLine? _faultLine(MicrophoneHearing hearing) => switch (hearing) {
  MicrophoneHearing.unplugged => HearingLine.unplugged,
  MicrophoneHearing.lost => HearingLine.stopped,
  MicrophoneHearing.muted => HearingLine.muted,
  MicrophoneHearing.opening ||
  MicrophoneHearing.listening ||
  MicrophoneHearing.hearing => null,
};

HearingLine? hearingLineFor({
  required StagePhase phase,
  required Duration elapsed,
  required MicrophoneHearing hearing,
  required bool backDue,
}) {
  if (!_showsHearing(phase)) {
    return null;
  }
  final HearingLine? fault = _faultLine(hearing);
  if (fault != null) {
    return fault;
  }
  if (backDue) {
    return HearingLine.back;
  }
  if (phase == StagePhase.recording &&
      hearing == MicrophoneHearing.listening &&
      elapsed >= nothingHeardAfter) {
    return HearingLine.nothingHeard;
  }
  return null;
}

class SoundBackClock {
  Timer? _timer;

  bool get due => _timer?.isActive ?? false;

  void follow(
    MicrophoneHearing before,
    MicrophoneHearing after,
    VoidCallback changed,
  ) {
    if (after.isFault) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (before.isFault && after.isOpen) {
      _timer?.cancel();
      _timer = Timer(soundBackFor, changed);
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}

class HearingStatusLine extends StatelessWidget {
  const HearingStatusLine({
    super.key = hearingStatusLineKey,
    required this.line,
    this.textAlign = TextAlign.center,
  });

  final HearingLine line;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final Color ink = line.inkIn(RecorderInks.of(context));
    final double size = stageLayoutOf(context) == ShellLayout.sidebar
        ? _sidebarStatusSize
        : _bottomBarStatusSize;
    return Semantics(
      container: true,
      liveRegion: true,
      label: line.message,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Flexible(
            child: Text(
              line.message,
              textAlign: textAlign,
              style: TextStyle(
                fontFamily: TypographyTokens.accent,
                fontSize: size,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
          if (line.pointsToInput) ...<Widget>[
            const SizedBox(width: _glyphGap),
            MicrophoneGlyph(color: ink),
            const SizedBox(width: _glyphGap / 2),
            SizedBox.square(
              key: hearingPointerKey,
              dimension: _pointerSize,
              child: CustomPaint(painter: _UpwardPointerPainter(ink)),
            ),
          ],
        ],
      ),
    );
  }
}

class _UpwardPointerPainter extends CustomPainter {
  const _UpwardPointerPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _pointerStroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final double side = size.shortestSide;
    final Offset tip = Offset(side, 0);
    canvas.drawLine(Offset(0, side), tip, stroke);
    canvas.drawPath(
      Path()
        ..moveTo(side * 0.4, 0)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(side, side * 0.6),
      stroke,
    );
  }

  @override
  bool shouldRepaint(_UpwardPointerPainter oldDelegate) =>
      oldDelegate.color != color;
}
