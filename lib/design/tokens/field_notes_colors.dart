import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

@immutable
final class FieldNotesColors extends ThemeExtension<FieldNotesColors> {
  const FieldNotesColors({
    required this.page,
    required this.pageGradientInner,
    required this.pageGradientOuter,
    required this.panelTop,
    required this.panelBottom,
    required this.cardWarm,
    required this.cardLight,
    required this.cardBright,
    required this.cardAlt,
    required this.composerPaper,
    required this.paperShade,
    required this.titleBar,
    required this.hatchLight,
    required this.hatchMid,
    required this.hatchDark,
    required this.dangerSurface,
    required this.ink,
    required this.line,
    required this.shadow,
    required this.shadowTintBase,
    required this.pill,
    required this.inkSoft,
    required this.muted,
    required this.mutedDeep,
    required this.noticeInk,
    required this.noticeBodyInk,
    required this.placeholder,
    required this.dashMuted,
    required this.windowTitle,
    required this.sage,
    required this.lateNight,
    required this.accentInk,
    required this.coralLink,
    required this.accentInkStrong,
    required this.mutedInkStrong,
    required this.coralHover,
    required this.dangerInk,
    required this.waveMid,
    required this.waveLight,
    required this.accentBright,
    required this.accentDeep,
    required this.accentSoft,
    required this.accentTint,
    required this.accentRecord,
    required this.mediaRail,
    required this.mediaPlayed,
    required this.mediaBubble,
    required this.mediaBubbleInk,
    required this.mediaCta,
    required this.mediaCtaInk,
    required this.mediaCtaHover,
    required this.viewerRail,
    required this.viewerWaveform,
    required this.viewerStage,
    required this.viewerStageEdge,
    required this.viewerFadeStart,
    required this.viewerFadeEnd,
    required this.skyStar,
    required this.skyComet,
    required this.stageChrome,
    required this.recorderOrbRing,
    required this.recorderOrbOutline,
    required this.recorderPausedDot,
    required this.cometHead,
    required this.cometTrail,
    required this.cometTail,
  });

  static const FieldNotesColors light = FieldNotesColors(
    page: Color(0xFFD9CBB2),
    pageGradientInner: Color(0xFFE6D8BF),
    pageGradientOuter: Color(0xFFCDBD9F),
    panelTop: Color(0xFFEFE2CE),
    panelBottom: Color(0xFFE9DCC4),
    cardWarm: Color(0xFFF8EFE0),
    cardLight: Color(0xFFFFF5EA),
    cardBright: Color(0xFFFFFAF1),
    cardAlt: Color(0xFFF6EFE0),
    composerPaper: Color(0xFFFBF3E4),
    paperShade: Color(0xFFF3E7D4),
    titleBar: Color(0xFFE4D6BF),
    hatchLight: Color(0xFFECDFC8),
    hatchMid: Color(0xFFE2D3BA),
    hatchDark: Color(0xFFD9C9AE),
    dangerSurface: Color(0xFFFBECEA),
    ink: Color(0xFF4A3B2E),
    line: Color(0xFF4A3B2E),
    shadow: Color(0xFF4A3B2E),
    shadowTintBase: Color(0xFF4A3B2E),
    pill: Color(0xFF4A3B2E),
    inkSoft: Color(0xFF635544),
    muted: Color(0xFF635544),
    mutedDeep: Color(0xFF665440),
    noticeInk: Color(0xFF635543),
    noticeBodyInk: Color(0xFF5F554A),
    placeholder: Color(0xFF76674E),
    dashMuted: Color(0xFFC3B39A),
    windowTitle: Color(0xFF705A46),
    sage: Color(0xFF4C5B4C),
    lateNight: Color(0xFF4F6A4F),
    accentInk: Color(0xFF903B4C),
    coralLink: Color(0xFF8F3C4C),
    accentInkStrong: Color(0xFF9B4255),
    mutedInkStrong: Color(0xFF6A5C4A),
    coralHover: Color(0xFF9B4255),
    dangerInk: Color(0xFF9F2F25),
    waveMid: Color(0xFFDFA9B1),
    waveLight: Color(0xFFE6C0C5),
    accentBright: Color(0xFFE58D9C),
    accentDeep: Color(0xFFA54B5D),
    accentSoft: Color(0xFFD6959E),
    accentTint: Color(0xFFFFD5DB),
    accentRecord: Color(0xFFDA7185),
    mediaRail: Color(0x3D4A3B2E),
    mediaPlayed: Color(0xFFA84A5E),
    mediaBubble: Color(0xFFFFFAF1),
    mediaBubbleInk: Color(0xFF4A3B2E),
    mediaCta: Color(0xFF4A3B2E),
    mediaCtaInk: Color(0xFFFBF3E4),
    mediaCtaHover: Color(0xFF33271D),
    viewerRail: Color(0x4D4A3B2E),
    viewerWaveform: Color(0xFFC4929B),
    viewerStage: Color(0xFFE6D8BF),
    viewerStageEdge: Color(0xFFCDBD9F),
    viewerFadeStart: Color(0x00FBF3E4),
    viewerFadeEnd: Color(0xF5FBF3E4),
    skyStar: Color(0x5C6F605B),
    skyComet: Color(0xCC5C4E4A),
    stageChrome: Color(0xFF554737),
    recorderOrbRing: Color(0xFFF6ECDC),
    recorderOrbOutline: Color(0xFFB9A88A),
    recorderPausedDot: Color(0xFF8E6A1F),
    cometHead: Color(0xFF5C4E4A),
    cometTrail: Color(0xFFA54B5D),
    cometTail: Color(0xFF6F605B),
  );

  static const FieldNotesColors dark = FieldNotesColors(
    page: Color(0xFF0D0C0C),
    pageGradientInner: Color(0xFF191616),
    pageGradientOuter: Color(0xFF0A0909),
    panelTop: Color(0xFF1C1919),
    panelBottom: Color(0xFF181515),
    cardWarm: Color(0xFF272222),
    cardLight: Color(0xFF312A2A),
    cardBright: Color(0xFF1F1B1B),
    cardAlt: Color(0xFF242020),
    composerPaper: Color(0xFF292424),
    paperShade: Color(0xFF2B2626),
    titleBar: Color(0xFF221E1E),
    hatchLight: Color(0xFF2B2626),
    hatchMid: Color(0xFF322C2C),
    hatchDark: Color(0xFF383232),
    dangerSurface: Color(0xFF3B2320),
    ink: Color(0xFFEDE1E1),
    line: Color(0xFF968888),
    shadow: Color(0xFF060505),
    shadowTintBase: Color(0xFF000000),
    pill: Color(0xFF393332),
    inkSoft: Color(0xFFC0B2B1),
    muted: Color(0xFF9F9191),
    mutedDeep: Color(0xFFB9A9A9),
    noticeInk: Color(0xFFAB9B9B),
    noticeBodyInk: Color(0xFFC0B2B1),
    placeholder: Color(0xFF99908F),
    dashMuted: Color(0xFF574F4F),
    windowTitle: Color(0xFF8F8382),
    sage: Color(0xFFA0B9A0),
    lateNight: Color(0xFFA9C2A9),
    accentInk: Color(0xFFE692A0),
    coralLink: Color(0xFFE38F9D),
    accentInkStrong: Color(0xFFE692A0),
    mutedInkStrong: Color(0xFFB9A9A9),
    coralHover: Color(0xFFEDA8B2),
    dangerInk: Color(0xFFEF7466),
    waveMid: Color(0xFF7D4E56),
    waveLight: Color(0xFF56393E),
    accentBright: Color(0xFFDF8796),
    accentDeep: Color(0xFF97384E),
    accentSoft: Color(0xFFD399A1),
    accentTint: Color(0xFFF6D4D8),
    accentRecord: Color(0xFFC86075),
    mediaRail: Color(0x38EDE1E1),
    mediaPlayed: Color(0xFFE3889A),
    mediaBubble: Color(0xEB0E0B09),
    mediaBubbleInk: Color(0xFFF3E6D1),
    mediaCta: Color(0xFFF3E6D1),
    mediaCtaInk: Color(0xFF1C1713),
    mediaCtaHover: Color(0xFFFFF4E2),
    viewerRail: Color(0x52EDE1E1),
    viewerWaveform: Color(0xFF8C5C63),
    viewerStage: Color(0xFF1C1713),
    viewerStageEdge: Color(0xFF0E0B09),
    viewerFadeStart: Color(0x001C1919),
    viewerFadeEnd: Color(0xF01C1919),
    skyStar: Color(0x8AF3E6D1),
    skyComet: Color(0xB3FBF3E4),
    stageChrome: Color(0xFFB7A58C),
    recorderOrbRing: Color(0xEBF3E6D1),
    recorderOrbOutline: Color(0x00F3E6D1),
    recorderPausedDot: Color(0xFFD9B36B),
    cometHead: Color(0xFFF3E6D1),
    cometTrail: Color(0xFFE58D9C),
    cometTail: Color(0xFFF3E6D1),
  );

  static FieldNotesColors of(BuildContext context) =>
      Theme.of(context).extension<FieldNotesColors>() ?? light;

  final Color page;
  final Color pageGradientInner;
  final Color pageGradientOuter;
  final Color panelTop;
  final Color panelBottom;
  final Color cardWarm;
  final Color cardLight;
  final Color cardBright;
  final Color cardAlt;
  final Color composerPaper;
  final Color paperShade;
  final Color titleBar;
  final Color hatchLight;
  final Color hatchMid;
  final Color hatchDark;
  final Color dangerSurface;
  final Color ink;
  final Color line;
  final Color shadow;
  final Color shadowTintBase;
  final Color pill;
  final Color inkSoft;
  final Color muted;
  final Color mutedDeep;
  final Color noticeInk;
  final Color noticeBodyInk;
  final Color placeholder;
  final Color dashMuted;
  final Color windowTitle;
  final Color sage;
  final Color lateNight;
  final Color accentInk;
  final Color coralLink;
  final Color accentInkStrong;
  final Color mutedInkStrong;
  final Color coralHover;
  final Color dangerInk;
  final Color waveMid;
  final Color waveLight;
  final Color accentBright;
  final Color accentDeep;
  final Color accentSoft;
  final Color accentTint;
  final Color accentRecord;
  final Color mediaRail;
  final Color mediaPlayed;
  final Color mediaBubble;
  final Color mediaBubbleInk;
  final Color mediaCta;
  final Color mediaCtaInk;
  final Color mediaCtaHover;
  final Color viewerRail;
  final Color viewerWaveform;
  final Color viewerStage;
  final Color viewerStageEdge;
  final Color viewerFadeStart;
  final Color viewerFadeEnd;
  final Color skyStar;
  final Color skyComet;
  final Color stageChrome;
  final Color recorderOrbRing;
  final Color recorderOrbOutline;
  final Color recorderPausedDot;
  final Color cometHead;
  final Color cometTrail;
  final Color cometTail;

  Color get ink08 => ink.withAlpha(0x14);
  Color get ink12 => ink.withAlpha(0x1F);
  Color get ink14 => ink.withAlpha(0x24);
  Color get ink16 => ink.withAlpha(0x29);
  Color get ink18 => ink.withAlpha(0x2E);
  Color get ink20 => ink.withAlpha(0x33);
  Color get ink22 => ink.withAlpha(0x38);
  Color get ink25 => ink.withAlpha(0x40);
  Color get ink28 => ink.withAlpha(0x47);
  Color get ink30 => ink.withAlpha(0x4D);
  Color get ink32 => ink.withAlpha(0x52);
  Color get ink34 => ink.withAlpha(0x57);
  Color get ink35 => ink.withAlpha(0x59);
  Color get ink40 => ink.withAlpha(0x66);

  Color shadowTint(int alpha) => shadowTintBase.withAlpha(alpha);

  @override
  FieldNotesColors copyWith({
    Color? page,
    Color? pageGradientInner,
    Color? pageGradientOuter,
    Color? panelTop,
    Color? panelBottom,
    Color? cardWarm,
    Color? cardLight,
    Color? cardBright,
    Color? cardAlt,
    Color? composerPaper,
    Color? paperShade,
    Color? titleBar,
    Color? hatchLight,
    Color? hatchMid,
    Color? hatchDark,
    Color? dangerSurface,
    Color? ink,
    Color? line,
    Color? shadow,
    Color? shadowTintBase,
    Color? pill,
    Color? inkSoft,
    Color? muted,
    Color? mutedDeep,
    Color? noticeInk,
    Color? noticeBodyInk,
    Color? placeholder,
    Color? dashMuted,
    Color? windowTitle,
    Color? sage,
    Color? lateNight,
    Color? accentInk,
    Color? coralLink,
    Color? accentInkStrong,
    Color? mutedInkStrong,
    Color? coralHover,
    Color? dangerInk,
    Color? waveMid,
    Color? waveLight,
    Color? accentBright,
    Color? accentDeep,
    Color? accentSoft,
    Color? accentTint,
    Color? accentRecord,
    Color? mediaRail,
    Color? mediaPlayed,
    Color? mediaBubble,
    Color? mediaBubbleInk,
    Color? mediaCta,
    Color? mediaCtaInk,
    Color? mediaCtaHover,
    Color? viewerRail,
    Color? viewerWaveform,
    Color? viewerStage,
    Color? viewerStageEdge,
    Color? viewerFadeStart,
    Color? viewerFadeEnd,
    Color? skyStar,
    Color? skyComet,
    Color? stageChrome,
    Color? recorderOrbRing,
    Color? recorderOrbOutline,
    Color? recorderPausedDot,
    Color? cometHead,
    Color? cometTrail,
    Color? cometTail,
  }) {
    return FieldNotesColors(
      page: page ?? this.page,
      pageGradientInner: pageGradientInner ?? this.pageGradientInner,
      pageGradientOuter: pageGradientOuter ?? this.pageGradientOuter,
      panelTop: panelTop ?? this.panelTop,
      panelBottom: panelBottom ?? this.panelBottom,
      cardWarm: cardWarm ?? this.cardWarm,
      cardLight: cardLight ?? this.cardLight,
      cardBright: cardBright ?? this.cardBright,
      cardAlt: cardAlt ?? this.cardAlt,
      composerPaper: composerPaper ?? this.composerPaper,
      paperShade: paperShade ?? this.paperShade,
      titleBar: titleBar ?? this.titleBar,
      hatchLight: hatchLight ?? this.hatchLight,
      hatchMid: hatchMid ?? this.hatchMid,
      hatchDark: hatchDark ?? this.hatchDark,
      dangerSurface: dangerSurface ?? this.dangerSurface,
      ink: ink ?? this.ink,
      line: line ?? this.line,
      shadow: shadow ?? this.shadow,
      shadowTintBase: shadowTintBase ?? this.shadowTintBase,
      pill: pill ?? this.pill,
      inkSoft: inkSoft ?? this.inkSoft,
      muted: muted ?? this.muted,
      mutedDeep: mutedDeep ?? this.mutedDeep,
      noticeInk: noticeInk ?? this.noticeInk,
      noticeBodyInk: noticeBodyInk ?? this.noticeBodyInk,
      placeholder: placeholder ?? this.placeholder,
      dashMuted: dashMuted ?? this.dashMuted,
      windowTitle: windowTitle ?? this.windowTitle,
      sage: sage ?? this.sage,
      lateNight: lateNight ?? this.lateNight,
      accentInk: accentInk ?? this.accentInk,
      coralLink: coralLink ?? this.coralLink,
      accentInkStrong: accentInkStrong ?? this.accentInkStrong,
      mutedInkStrong: mutedInkStrong ?? this.mutedInkStrong,
      coralHover: coralHover ?? this.coralHover,
      dangerInk: dangerInk ?? this.dangerInk,
      waveMid: waveMid ?? this.waveMid,
      waveLight: waveLight ?? this.waveLight,
      accentBright: accentBright ?? this.accentBright,
      accentDeep: accentDeep ?? this.accentDeep,
      accentSoft: accentSoft ?? this.accentSoft,
      accentTint: accentTint ?? this.accentTint,
      accentRecord: accentRecord ?? this.accentRecord,
      mediaRail: mediaRail ?? this.mediaRail,
      mediaPlayed: mediaPlayed ?? this.mediaPlayed,
      mediaBubble: mediaBubble ?? this.mediaBubble,
      mediaBubbleInk: mediaBubbleInk ?? this.mediaBubbleInk,
      mediaCta: mediaCta ?? this.mediaCta,
      mediaCtaInk: mediaCtaInk ?? this.mediaCtaInk,
      mediaCtaHover: mediaCtaHover ?? this.mediaCtaHover,
      viewerRail: viewerRail ?? this.viewerRail,
      viewerWaveform: viewerWaveform ?? this.viewerWaveform,
      viewerStage: viewerStage ?? this.viewerStage,
      viewerStageEdge: viewerStageEdge ?? this.viewerStageEdge,
      viewerFadeStart: viewerFadeStart ?? this.viewerFadeStart,
      viewerFadeEnd: viewerFadeEnd ?? this.viewerFadeEnd,
      skyStar: skyStar ?? this.skyStar,
      skyComet: skyComet ?? this.skyComet,
      stageChrome: stageChrome ?? this.stageChrome,
      recorderOrbRing: recorderOrbRing ?? this.recorderOrbRing,
      recorderOrbOutline: recorderOrbOutline ?? this.recorderOrbOutline,
      recorderPausedDot: recorderPausedDot ?? this.recorderPausedDot,
      cometHead: cometHead ?? this.cometHead,
      cometTrail: cometTrail ?? this.cometTrail,
      cometTail: cometTail ?? this.cometTail,
    );
  }

  @override
  FieldNotesColors lerp(
    covariant ThemeExtension<FieldNotesColors>? other,
    double t,
  ) {
    if (other is! FieldNotesColors) {
      return this;
    }
    return FieldNotesColors(
      page: Color.lerp(page, other.page, t)!,
      pageGradientInner: Color.lerp(
        pageGradientInner,
        other.pageGradientInner,
        t,
      )!,
      pageGradientOuter: Color.lerp(
        pageGradientOuter,
        other.pageGradientOuter,
        t,
      )!,
      panelTop: Color.lerp(panelTop, other.panelTop, t)!,
      panelBottom: Color.lerp(panelBottom, other.panelBottom, t)!,
      cardWarm: Color.lerp(cardWarm, other.cardWarm, t)!,
      cardLight: Color.lerp(cardLight, other.cardLight, t)!,
      cardBright: Color.lerp(cardBright, other.cardBright, t)!,
      cardAlt: Color.lerp(cardAlt, other.cardAlt, t)!,
      composerPaper: Color.lerp(composerPaper, other.composerPaper, t)!,
      paperShade: Color.lerp(paperShade, other.paperShade, t)!,
      titleBar: Color.lerp(titleBar, other.titleBar, t)!,
      hatchLight: Color.lerp(hatchLight, other.hatchLight, t)!,
      hatchMid: Color.lerp(hatchMid, other.hatchMid, t)!,
      hatchDark: Color.lerp(hatchDark, other.hatchDark, t)!,
      dangerSurface: Color.lerp(dangerSurface, other.dangerSurface, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      line: Color.lerp(line, other.line, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      shadowTintBase: Color.lerp(shadowTintBase, other.shadowTintBase, t)!,
      pill: Color.lerp(pill, other.pill, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      mutedDeep: Color.lerp(mutedDeep, other.mutedDeep, t)!,
      noticeInk: Color.lerp(noticeInk, other.noticeInk, t)!,
      noticeBodyInk: Color.lerp(noticeBodyInk, other.noticeBodyInk, t)!,
      placeholder: Color.lerp(placeholder, other.placeholder, t)!,
      dashMuted: Color.lerp(dashMuted, other.dashMuted, t)!,
      windowTitle: Color.lerp(windowTitle, other.windowTitle, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      lateNight: Color.lerp(lateNight, other.lateNight, t)!,
      accentInk: Color.lerp(accentInk, other.accentInk, t)!,
      coralLink: Color.lerp(coralLink, other.coralLink, t)!,
      accentInkStrong: Color.lerp(accentInkStrong, other.accentInkStrong, t)!,
      mutedInkStrong: Color.lerp(mutedInkStrong, other.mutedInkStrong, t)!,
      coralHover: Color.lerp(coralHover, other.coralHover, t)!,
      dangerInk: Color.lerp(dangerInk, other.dangerInk, t)!,
      waveMid: Color.lerp(waveMid, other.waveMid, t)!,
      waveLight: Color.lerp(waveLight, other.waveLight, t)!,
      accentBright: Color.lerp(accentBright, other.accentBright, t)!,
      accentDeep: Color.lerp(accentDeep, other.accentDeep, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentTint: Color.lerp(accentTint, other.accentTint, t)!,
      accentRecord: Color.lerp(accentRecord, other.accentRecord, t)!,
      mediaRail: Color.lerp(mediaRail, other.mediaRail, t)!,
      mediaPlayed: Color.lerp(mediaPlayed, other.mediaPlayed, t)!,
      mediaBubble: Color.lerp(mediaBubble, other.mediaBubble, t)!,
      mediaBubbleInk: Color.lerp(mediaBubbleInk, other.mediaBubbleInk, t)!,
      mediaCta: Color.lerp(mediaCta, other.mediaCta, t)!,
      mediaCtaInk: Color.lerp(mediaCtaInk, other.mediaCtaInk, t)!,
      mediaCtaHover: Color.lerp(mediaCtaHover, other.mediaCtaHover, t)!,
      viewerRail: Color.lerp(viewerRail, other.viewerRail, t)!,
      viewerWaveform: Color.lerp(viewerWaveform, other.viewerWaveform, t)!,
      viewerStage: Color.lerp(viewerStage, other.viewerStage, t)!,
      viewerStageEdge: Color.lerp(viewerStageEdge, other.viewerStageEdge, t)!,
      viewerFadeStart: Color.lerp(viewerFadeStart, other.viewerFadeStart, t)!,
      viewerFadeEnd: Color.lerp(viewerFadeEnd, other.viewerFadeEnd, t)!,
      skyStar: Color.lerp(skyStar, other.skyStar, t)!,
      skyComet: Color.lerp(skyComet, other.skyComet, t)!,
      stageChrome: Color.lerp(stageChrome, other.stageChrome, t)!,
      recorderOrbRing: Color.lerp(recorderOrbRing, other.recorderOrbRing, t)!,
      recorderOrbOutline: Color.lerp(
        recorderOrbOutline,
        other.recorderOrbOutline,
        t,
      )!,
      recorderPausedDot: Color.lerp(
        recorderPausedDot,
        other.recorderPausedDot,
        t,
      )!,
      cometHead: Color.lerp(cometHead, other.cometHead, t)!,
      cometTrail: Color.lerp(cometTrail, other.cometTrail, t)!,
      cometTail: Color.lerp(cometTail, other.cometTail, t)!,
    );
  }

  List<Color> get _values => <Color>[
    page,
    pageGradientInner,
    pageGradientOuter,
    panelTop,
    panelBottom,
    cardWarm,
    cardLight,
    cardBright,
    cardAlt,
    composerPaper,
    paperShade,
    titleBar,
    hatchLight,
    hatchMid,
    hatchDark,
    dangerSurface,
    ink,
    line,
    shadow,
    shadowTintBase,
    pill,
    inkSoft,
    muted,
    mutedDeep,
    noticeInk,
    noticeBodyInk,
    placeholder,
    dashMuted,
    windowTitle,
    sage,
    lateNight,
    accentInk,
    coralLink,
    accentInkStrong,
    mutedInkStrong,
    coralHover,
    dangerInk,
    waveMid,
    waveLight,
    accentBright,
    accentDeep,
    accentSoft,
    accentTint,
    accentRecord,
    mediaRail,
    mediaPlayed,
    mediaBubble,
    mediaBubbleInk,
    mediaCta,
    mediaCtaInk,
    mediaCtaHover,
    viewerRail,
    viewerWaveform,
    viewerStage,
    viewerStageEdge,
    viewerFadeStart,
    viewerFadeEnd,
    skyStar,
    skyComet,
    stageChrome,
    recorderOrbRing,
    recorderOrbOutline,
    recorderPausedDot,
    cometHead,
    cometTrail,
    cometTail,
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is FieldNotesColors && listEquals(_values, other._values);
  }

  @override
  int get hashCode => Object.hashAll(_values);
}
