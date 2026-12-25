import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show UncontrolledProviderScope;

import '../../../data/media/video_frames.dart';
import '../../../design/interaction/min_target.dart';
import '../../../design/tokens/tokens.dart';
import '../../../domain/platform/desktop_platform.dart';
import '../cards/voice_waveform.dart';
import '../playback/video_playback.dart';
import 'transport_bar.dart';
import 'transport_keys.dart';
import 'transport_timeline.dart';

export 'transport_bar.dart'
    show
        TransportValue,
        VideoChrome,
        transportReadoutHold,
        videoChromeColors,
        videoChromeEdge,
        videoChromeInk;

enum TransportKind { video, voice }

enum TransportMode { card, viewer }

const String transportVideoPositionLabel = 'Video position';
const Key transportVideoTimelineKey = ValueKey<String>('video-scrub-bar');
const Key videoSkipLabelKey = ValueKey<String>('video-skip-label');
const Key videoBottomShadeKey = ValueKey<String>('video-bottom-shade');

const double videoShadeFullHeight = 168;
const double videoShadeDayHeight = 132;
const double videoBottomShadePeak = 0.72;
const Color _shadeBlack = Color(0xFF000000);
const int _shadeSteps = 16;
const EdgeInsets _viewerVideoDayPadding = EdgeInsets.fromLTRB(24, 72, 24, 6);

double videoShadeAt(
  double distance, {
  required double height,
  required double peak,
  double hold = 0,
}) {
  final double eased = height - hold;
  final double t = eased <= 0
      ? (distance <= hold ? 0.0 : 1.0)
      : ((distance - hold) / eased).clamp(0.0, 1.0);
  return peak * (1 - t * t * (3 - 2 * t));
}

LinearGradient videoShadeGradient({
  required bool fromTop,
  required double peak,
  double holdShare = 0,
}) {
  final double hold = holdShare.clamp(0.0, 1.0);
  final List<double> easedStops = <double>[
    for (int step = 0; step <= _shadeSteps; step += 1)
      hold + (1 - hold) * step / _shadeSteps,
  ];
  final List<double> stops = <double>[if (hold > 0) 0, ...easedStops];
  return LinearGradient(
    begin: fromTop ? Alignment.topCenter : Alignment.bottomCenter,
    end: fromTop ? Alignment.bottomCenter : Alignment.topCenter,
    colors: <Color>[
      for (final double stop in stops)
        _shadeBlack.withValues(
          alpha: videoShadeAt(stop, height: 1, peak: peak, hold: hold),
        ),
    ],
    stops: stops,
  );
}

double videoShadeHoldFor({
  required double reach,
  required double reference,
  required double height,
}) {
  if (reach <= reference || reference >= height) {
    return 0;
  }
  return ((reach - reference) / (1 - reference / height)).clamp(0.0, height);
}

class VideoShade extends StatelessWidget {
  const VideoShade({
    super.key,
    required this.height,
    required this.peak,
    required this.fromTop,
    this.hold = 0,
  });

  final double height;
  final double peak;
  final bool fromTop;
  final double hold;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: videoShadeGradient(
              fromTop: fromTop,
              peak: peak,
              holdShare: height <= 0 ? 0 : hold / height,
            ),
          ),
        ),
      ),
    );
  }
}

const double _railTimelineHeight = 24;

double _railHeightOn(TargetPlatform platform) =>
    math.max(minTargetOn(platform), _railTimelineHeight);

typedef _VideoReach = ({double text, double icon});
const double _viewerVoiceHeight = 128;
const double _viewerVoiceCompactHeight = 112;
const double _timelineGap = 4;
const double _viewerVoiceGap = 16;
const double _viewerVoiceMaxWidth = 880;
const Alignment _readoutAlignment = Alignment(0, -0.08);
const Alignment _skipLabelAlignment = Alignment(0, -0.6);
const Duration _skipLabelHold = Duration(milliseconds: 1200);
const double _skipLabelFadeFrom = 0.5;
const Color _skipLabelFace = Color(0x8C000000);
const Color _skipLabelInk = Color(0xFFFFFFFF);
const EdgeInsets _skipLabelPadding = EdgeInsets.symmetric(
  horizontal: 14,
  vertical: 8,
);
const BorderRadius _skipLabelRadius = BorderRadius.all(Radius.circular(18));
const double _skipLabelFontSize = 15;
const EdgeInsets _viewerVideoPadding = EdgeInsets.fromLTRB(24, 72, 24, 16);
const double _fitSidePadding = 24;
const double _fitNarrowSidePadding = 16;
const double _fitFixedTargets = 6;
const double _fitPlayGap = 4;
const double _fitVolumeTrack = 82;
const double _fitTimeAllowance = 100;
const EdgeInsets _viewerVideoCompactPadding = EdgeInsets.fromLTRB(
  16,
  56,
  16,
  36,
);
const EdgeInsets _viewerVoicePadding = EdgeInsets.fromLTRB(112, 96, 112, 48);
const EdgeInsets _viewerVoiceCompactPadding = EdgeInsets.fromLTRB(
  20,
  96,
  20,
  36,
);

String transportSeekReadout(Duration delta) =>
    '${delta.isNegative ? '-' : '+'}${delta.inSeconds.abs()} s';

String transportSkipLabel(Duration delta) {
  final int seconds = delta.inSeconds.abs();
  final String unit = seconds == 1 ? 'second' : 'seconds';
  return '${delta.isNegative ? 'Back' : 'Forward'} $seconds $unit';
}

class TransportActivityNotification extends Notification {
  const TransportActivityNotification();
}

class Transport extends StatefulWidget {
  const Transport({
    super.key,
    required this.kind,
    required this.mode,
    required this.value,
    this.peaks,
    this.mediaPath,
    this.tuning,
    this.compact,
    this.fitWidth = false,
    this.autofocus = false,
    this.playKey,
    this.onFullScreen,
    this.fullScreen = false,
    this.onBack,
    this.backLabel = 'Back',
    this.onMore,
    this.videoShadeHeight = videoShadeFullHeight,
  });

  final TransportKind kind;
  final TransportMode mode;
  final TransportValue value;
  final List<double>? peaks;
  final String? mediaPath;
  final PlaybackTuning? tuning;
  final bool? compact;
  final bool fitWidth;
  final bool autofocus;
  final Key? playKey;
  final VoidCallback? onFullScreen;
  final bool fullScreen;
  final VoidCallback? onBack;
  final String backLabel;
  final VoidCallback? onMore;
  final double videoShadeHeight;

  @override
  State<Transport> createState() => _TransportState();
}

class _TransportState extends State<Transport> {
  VideoFrames? _frames;
  Timer? _readoutTimer;
  String? _readout;
  int _readoutSerial = 0;

  @override
  void dispose() {
    _readoutTimer?.cancel();
    super.dispose();
  }

  PlaybackTuning get _tuning => widget.tuning ?? playbackTuning;

  bool get _inViewer => widget.mode == TransportMode.viewer;

  bool get _isVideo => widget.kind == TransportKind.video;

  bool get _canSeek =>
      widget.value.onSeek != null &&
      (widget.value.total ?? Duration.zero) > Duration.zero;

  bool _compactIn(BuildContext context) =>
      widget.compact ?? !isDesktopPlatform(Theme.of(context).platform);

  void _flash(String text) {
    if (!_inViewer) {
      return;
    }
    _readoutTimer?.cancel();
    setState(() {
      _readout = text;
      _readoutSerial += 1;
    });
    _readoutTimer = Timer(
      _isVideo ? _skipLabelHold : transportReadoutHold,
      _clearReadout,
    );
  }

  void _clearReadout() {
    if (mounted) {
      setState(() => _readout = null);
    }
  }

  void _announceActivity() =>
      const TransportActivityNotification().dispatch(context);

  void _seekTo(Duration target) {
    final TransportValue value = widget.value;
    final Duration? total = value.total;
    if (total != null) {
      value.onSeek?.call(clampPlaybackPosition(target, total));
    }
  }

  void _seekBy(Duration delta) {
    _seekTo(widget.value.position + delta);
    _flash(_isVideo ? transportSkipLabel(delta) : transportSeekReadout(delta));
  }

  void _seekToShare(double share) {
    final Duration? total = widget.value.total;
    if (total != null) {
      _seekTo(Duration(milliseconds: (total.inMilliseconds * share).round()));
    }
  }

  void _volumeBy(double delta) {
    final PlaybackTuning tuning = _tuning;
    tuning.setVolume(tuning.volume + delta);
    _flash(transportVolumePhrase(tuning.volume));
  }

  void _toggleMute() {
    final PlaybackTuning tuning = _tuning;
    tuning.toggleMute();
    _flash(tuning.muted ? 'Muted' : 'Sound on');
  }

  Map<LogicalKeyboardKey, VoidCallback> _bindings(BuildContext context) {
    final bool canSeek = _canSeek;
    final bool hasVolumeControls = isDesktopPlatform(
      Theme.of(context).platform,
    );
    return transportKeyBindings(
      onToggle: widget.value.onToggle,
      onSeekBy: canSeek ? _seekBy : null,
      onSeekToShare: canSeek ? _seekToShare : null,
      onVolumeBy: hasVolumeControls ? _volumeBy : null,
      onMute: hasVolumeControls ? _toggleMute : null,
      onFullScreen: widget.onFullScreen,
      onFrameStep: canSeek && _isVideo && !widget.value.isPlaying
          ? (Duration delta) => _seekTo(widget.value.position + delta)
          : null,
    );
  }

  VideoFrames? _findFrames() => context
      .findAncestorWidgetOfExactType<UncontrolledProviderScope>()
      ?.container
      .read(videoFramesProvider);

  Future<Uint8List?> _frameAt(Duration position) async {
    final String? path = widget.mediaPath;
    final VideoFrames? frames = _frames ??= _findFrames();
    if (path == null || frames == null) {
      return null;
    }
    return frames.frameAt(path, position);
  }

  double _voiceHeight(bool compact) {
    if (!_inViewer) {
      return voiceWaveformTargetHeight;
    }
    return compact ? _viewerVoiceCompactHeight : _viewerVoiceHeight;
  }

  Widget _timeline(
    BuildContext context,
    TransportPalette palette,
    bool compact,
  ) {
    final TransportValue value = widget.value;
    final Duration? total = value.total;
    if (!_isVideo) {
      final int totalMs = total?.inMilliseconds ?? 0;
      return VoiceWaveform(
        peaks: widget.peaks,
        active: value.active,
        progress: totalMs <= 0
            ? 0
            : (value.position.inMilliseconds / totalMs).clamp(0.0, 1.0),
        total: total,
        height: _voiceHeight(compact),
        barsHeight: _inViewer ? _voiceHeight(compact) : voiceWaveformBarsHeight,
        palette: palette,
        onSeek: value.onSeek,
      );
    }
    final double height = _railHeight(context);
    return TransportTimeline(
      pressKey: transportVideoTimelineKey,
      label: transportVideoPositionLabel,
      position: value.position,
      total: total,
      onSeek: value.onSeek,
      onScrubUpdate: value.onScrubUpdate,
      onScrubEnd: value.onScrubEnd,
      palette: palette,
      height: height,
      frameAt: widget.mediaPath == null ? null : _frameAt,
      frameSize: _inViewer ? transportViewerFrameSize : transportCardFrameSize,
    );
  }

  double _railHeight(BuildContext context) =>
      _railHeightOn(Theme.of(context).platform);

  VoidCallback? get _onBack10 =>
      _canSeek ? () => _seekBy(-transportSkipStep) : null;

  VoidCallback? get _onForward10 =>
      _canSeek ? () => _seekBy(transportSkipStep) : null;

  TransportPlayFace get _playFace {
    if (!_inViewer) {
      return TransportPlayFace.accent;
    }
    return _isVideo ? TransportPlayFace.quiet : TransportPlayFace.cta;
  }

  Widget _controls(
    BuildContext context,
    TransportPalette palette,
    bool compact,
    _Fit fit, {
    Widget? timeline,
  }) {
    final PlaybackTuning tuning = _tuning;
    if (_inViewer && compact) {
      return TransportDock(
        value: widget.value,
        tuning: tuning,
        onBack10: _onBack10,
        onForward10: _onForward10,
        playKey: widget.playKey,
        onBack: widget.onBack,
        backLabel: widget.backLabel,
        onMore: widget.onMore,
        timeline: timeline,
      );
    }
    return TransportBar(
      value: widget.value,
      tuning: tuning,
      face: _playFace,
      rail: palette.rail,
      volumeAlwaysOpen: _inViewer && fit.volumeOpen,
      showSpeed: fit.speed,
      onBack10: _onBack10,
      onForward10: _onForward10,
      playKey: widget.playKey,
      onFullScreen: _inViewer ? widget.onFullScreen : null,
      fullScreen: widget.fullScreen,
    );
  }

  Widget _track(BuildContext context, bool compact, _Fit fit) {
    final FieldNotesColors colors = context.colors;
    final TransportPalette palette = _inViewer
        ? TransportPalette.viewer(colors)
        : TransportPalette.card(colors);
    final Widget timeline = _timeline(context, palette, compact);
    if (_inViewer && compact && _isVideo) {
      return _controls(context, palette, compact, fit, timeline: timeline);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        timeline,
        SizedBox(
          height: _inViewer && !_isVideo ? _viewerVoiceGap : _timelineGap,
        ),
        _controls(context, palette, compact, fit),
      ],
    );
  }

  _Fit _fitFor(BuildContext context, double width) {
    final double target = minIconTargetOn(Theme.of(context).platform);
    final double time =
        _fitTimeAllowance * MediaQuery.textScalerOf(context).scale(1);
    final double base = _fitFixedTargets * target + _fitPlayGap + time;
    final double roomy = width - 2 * _fitSidePadding;
    if (roomy >= base + _fitVolumeTrack) {
      return _Fit.roomy;
    }
    final double narrow = width - 2 * _fitNarrowSidePadding;
    if (narrow >= base) {
      return _Fit.closedVolume;
    }
    return _Fit.bare;
  }

  EdgeInsets get _viewerVideoBase =>
      widget.videoShadeHeight < videoShadeFullHeight
      ? _viewerVideoDayPadding
      : _viewerVideoPadding;

  EdgeInsets _viewerVideoInsets(bool compact, _Fit fit) {
    if (compact) {
      return _viewerVideoCompactPadding;
    }
    return _viewerVideoBase.copyWith(
      left: fit.sidePadding,
      right: fit.sidePadding,
    );
  }

  _VideoReach _videoReachOn(TargetPlatform platform, bool compact) {
    final double rail = _railHeightOn(platform);
    final double bar = minIconTargetOn(platform);
    if (compact) {
      final double timeRow =
          _viewerVideoCompactPadding.bottom +
          transportDockPlayDiameter +
          transportDockRowGap +
          math.max(rail, bar) / 2;
      return (text: timeRow, icon: timeRow);
    }
    final double bottom = _viewerVideoBase.bottom;
    return (
      text: bottom + bar / 2,
      icon: bottom + bar + _timelineGap + rail / 2,
    );
  }

  double _videoShadeHold(BuildContext context, bool compact) {
    final double height = widget.videoShadeHeight;
    final _VideoReach reach = _videoReachOn(
      Theme.of(context).platform,
      compact,
    );
    final _VideoReach macOS = _videoReachOn(TargetPlatform.macOS, false);
    return math.max(
      videoShadeHoldFor(
        reach: reach.text,
        reference: macOS.text,
        height: height,
      ),
      videoShadeHoldFor(
        reach: reach.icon,
        reference: macOS.icon,
        height: height,
      ),
    );
  }

  Widget _viewerVideo(
    BuildContext context,
    Widget track,
    bool compact,
    _Fit fit,
  ) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: VideoShade(
            key: videoBottomShadeKey,
            height: widget.videoShadeHeight,
            peak: videoBottomShadePeak,
            fromTop: false,
            hold: _videoShadeHold(context, compact),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Padding(
            padding: _viewerVideoInsets(compact, fit),
            child: track,
          ),
        ),
        ..._readoutLayer(),
      ],
    );
  }

  Widget _viewerVoice(Widget track, bool compact) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Padding(
          padding: compact ? _viewerVoiceCompactPadding : _viewerVoicePadding,
          child: Align(
            alignment: compact ? Alignment.bottomCenter : Alignment.center,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _viewerVoiceMaxWidth),
              child: track,
            ),
          ),
        ),
        ..._readoutLayer(),
      ],
    );
  }

  List<Widget> _readoutLayer() {
    final String? readout = _readout;
    if (readout == null) {
      return const <Widget>[];
    }
    return <Widget>[
      Positioned.fill(
        child: IgnorePointer(
          child: Align(
            alignment: _isVideo ? _skipLabelAlignment : _readoutAlignment,
            child: KeyedSubtree(
              key: ValueKey<int>(_readoutSerial),
              child: _isVideo
                  ? VideoSkipLabel(key: videoSkipLabelKey, text: readout)
                  : TransportReadout(text: readout),
            ),
          ),
        ),
      ),
    ];
  }

  Widget _laidOut(BuildContext context, bool compact, _Fit fit) {
    return ListenableBuilder(
      listenable: _tuning,
      builder: (BuildContext context, Widget? child) {
        final Widget track = _track(context, compact, fit);
        final Widget laidOut = switch ((widget.mode, widget.kind)) {
          (TransportMode.card, _) => track,
          (TransportMode.viewer, TransportKind.video) => _viewerVideo(
            context,
            track,
            compact,
            fit,
          ),
          (TransportMode.viewer, TransportKind.voice) => _viewerVoice(
            track,
            compact,
          ),
        };
        return TransportKeys(
          bindings: _bindings(context),
          takesFocus: _inViewer,
          autofocus: widget.autofocus,
          onHandled: _announceActivity,
          child: laidOut,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget laidOut = _fitted(context);
    if (_inViewer && _isVideo) {
      return VideoChrome(child: laidOut);
    }
    return laidOut;
  }

  Widget _fitted(BuildContext context) {
    final bool compact = _compactIn(context);
    if (!widget.fitWidth) {
      return _laidOut(context, compact, _Fit.roomy);
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) =>
          _laidOut(context, compact, _fitFor(context, constraints.maxWidth)),
    );
  }
}

enum _Fit {
  roomy(_fitSidePadding, true, true),
  closedVolume(_fitNarrowSidePadding, false, true),
  bare(_fitNarrowSidePadding, false, false);

  const _Fit(this.sidePadding, this.volumeOpen, this.speed);

  final double sidePadding;
  final bool volumeOpen;
  final bool speed;
}

class VideoSkipLabel extends StatelessWidget {
  const VideoSkipLabel({super.key, required this.text});

  final String text;

  double _opacityAt(double progress) => progress < _skipLabelFadeFrom
      ? 1
      : (1 - progress) / (1 - _skipLabelFadeFrom);

  @override
  Widget build(BuildContext context) {
    final bool still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget face = DecoratedBox(
      decoration: const BoxDecoration(
        color: _skipLabelFace,
        borderRadius: _skipLabelRadius,
      ),
      child: Padding(
        padding: _skipLabelPadding,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          style: context.textStyles.captionSans.copyWith(
            color: _skipLabelInk,
            fontSize: _skipLabelFontSize,
            fontWeight: FontWeight.w600,
            height: 1,
            decoration: TextDecoration.none,
            shadows: videoChromeEdge,
          ),
        ),
      ),
    );
    return Semantics(
      liveRegion: true,
      label: text,
      child: ExcludeSemantics(
        child: still
            ? face
            : TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: _skipLabelHold,
                builder: (
                  BuildContext context,
                  double progress,
                  Widget? child,
                ) => Opacity(opacity: _opacityAt(progress), child: child),
                child: face,
              ),
      ),
    );
  }
}
