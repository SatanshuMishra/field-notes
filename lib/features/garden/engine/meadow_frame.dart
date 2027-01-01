import 'dart:ui';

import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_ambience.dart';
import 'package:field_notes/features/garden/scene/meadow_palette.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/scene/meadow_world.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter/foundation.dart';

String? meadowStageCaption({
  required int year,
  required int growthPoint,
  required int daysInYear,
  required MeadowSceneMode mode,
}) {
  if (mode == MeadowSceneMode.full) {
    return null;
  }
  return growthPoint >= daysInYear ? '$year' : '$year · still growing';
}

@immutable
class MeadowFrame {
  const MeadowFrame({
    required this.palette,
    required this.viewport,
    required this.time,
    required this.animate,
    required this.growthPoint,
    required this.mode,
    this.heaviest,
    this.bees = const <MeadowFlyerPose>[],
    this.butterflies = const <MeadowFlyerPose>[],
    this.fireflies = const <MeadowFireflyPose>[],
    this.growAnimated = false,
    this.reveals = const <int, double>{},
    this.highlight,
    this.previousHighlight,
    this.highlightSince = double.negativeInfinity,
    this.spot,
    this.caption,
    this.season = const SeasonMoment.settled(Season.summer),
  });

  final MeadowPalette palette;
  final MeadowViewport viewport;
  final double time;
  final bool animate;
  final int growthPoint;
  final MeadowSceneMode mode;
  final MeadowWindow? heaviest;
  final List<MeadowFlyerPose> bees;
  final List<MeadowFlyerPose> butterflies;
  final List<MeadowFireflyPose> fireflies;
  final bool growAnimated;
  final Map<int, double> reveals;
  final MeadowRange? highlight;
  final MeadowRange? previousHighlight;
  final double highlightSince;
  final Offset? spot;
  final String? caption;
  final SeasonMoment season;

  MeadowFrame withPalette(MeadowPalette palette, {SeasonMoment? season}) =>
      MeadowFrame(
        palette: palette,
        viewport: viewport,
        time: time,
        animate: animate,
        growthPoint: growthPoint,
        mode: mode,
        heaviest: heaviest,
        bees: bees,
        butterflies: butterflies,
        fireflies: fireflies,
        growAnimated: growAnimated,
        reveals: reveals,
        highlight: highlight,
        previousHighlight: previousHighlight,
        highlightSince: highlightSince,
        spot: spot,
        caption: caption,
        season: season ?? this.season,
      );

  double get now => animate ? time : 0;

  double phase(double phase) => animate ? phase : 0;
}
