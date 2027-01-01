import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:field_notes/app/shell/system_bars.dart';
import 'package:field_notes/design/feedback/feedback.dart';
import 'package:field_notes/design/focus/focus_ring.dart';
import 'package:field_notes/design/glass/glass.dart';
import 'package:field_notes/design/icons/glyph_cross_fade.dart';
import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/typography.dart';
import 'package:field_notes/design/widgets/icon_sticker_button.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/platform/meadow_picture_out.dart';
import 'package:field_notes/features/garden/render/meadow_picture.dart';
import 'package:field_notes/features/garden/model/meadow_time_of_day.dart';
import 'package:field_notes/features/garden/model/meadow_view_state.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_stage.dart';
import 'package:field_notes/features/garden/scene/meadow_view.dart';
import 'package:field_notes/features/garden/sky/sky_astronomy.dart';
import 'package:field_notes/features/garden/sky/sky_location.dart';
import 'package:field_notes/features/garden/sky/sky_location_provider.dart';
import 'package:field_notes/features/garden/sky/sky_scene.dart';
import 'package:field_notes/features/garden/sky/sky_time.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart';
import 'package:field_notes/features/settings/settings_providers.dart';
import 'package:field_notes/state/repository_providers.dart';
import 'package:field_notes/state/settings_providers.dart';

const Duration meadowFullScreenFade = Duration(milliseconds: 350);
const String meadowFullScreenCloseLabel = 'Leave full screen';
const String meadowFullScreenCloseTooltip = 'Leave full screen (F)';
const String meadowFullScreenPlayLabel = meadowPlayTheDayLabel;
const String meadowFullScreenPauseLabel = meadowPauseLabel;
const String meadowSavePictureLabel = 'Save a picture';
const String meadowSavePictureHeading = 'save a picture';
const String meadowCopyImageLabel = 'Copy image';
const String meadowSavePngLabel = 'Save as PNG';
const String meadowSavePngDialogLabel = 'Save as PNG…';
const String meadowSavePngNote = 'to Pictures';
const String meadowPictureCopiedMessage = 'Picture copied.';
const String meadowPictureSavedMessage = 'Picture saved.';
const String meadowPictureFailedMessage = "Couldn't save the picture.";
const String meadowSeasonFailedMessage = "Couldn't change the season.";
const ValueKey<String> meadowSeasonMenuKey = ValueKey<String>(
  'meadow-season-menu',
);
const ValueKey<String> meadowFullScreenCloseKey = ValueKey<String>(
  'meadow-full-screen-close',
);
const ValueKey<String> meadowFullScreenPlayKey = ValueKey<String>(
  'meadow-full-screen-play',
);
const ValueKey<String> meadowFullScreenSaveKey = ValueKey<String>(
  'meadow-full-screen-save',
);
const ValueKey<String> meadowFullScreenRowKey = ValueKey<String>(
  'meadow-full-screen-row',
);
const ValueKey<String> meadowSaveMenuKey = ValueKey<String>('meadow-save-menu');
const ValueKey<String> meadowCopyImageKey = ValueKey<String>(
  'meadow-copy-image',
);
const ValueKey<String> meadowSavePngKey = ValueKey<String>('meadow-save-png');
const Color meadowFullScreenBackdrop = Color(0xFF1C1713);

const double _phoneRowLift = 12;
const double _deskRowBottom = 20;
const double _rowGap = 8;
const double _overlayGap = 12;
const double _menuGap = 10;
const double _deskMenuWidth = 236;
const double _deskRowHeight = 36;

String meadowPictureFileName(int year) => 'Field Notes meadow $year.png';

SeasonPick meadowSeasonPickOf(WidgetRef ref) =>
    ref.watch(appSettingsProvider).value?.meadowSeasonPick ??
    SeasonPick.followsYear;

Future<void> saveMeadowSeasonPick(
  BuildContext context,
  WidgetRef ref,
  SeasonPick pick,
) async {
  try {
    await ref.read(settingsRepositoryProvider).setMeadowSeasonPick(pick);
  } on Exception catch (error) {
    debugPrint('Could not save the meadow season: $error');
    if (context.mounted) {
      showTransientToast(
        context,
        meadowSeasonFailedMessage,
        glyph: IconStickerGlyph.close,
      );
    }
  }
}

int _minutesOf(DateTime instant) {
  final DateTime local = instant.toLocal();
  return local.hour * 60 + local.minute;
}

Future<void> openMeadowFullScreen(
  BuildContext context, {
  required MeadowFullScreenRequest request,
  required MeadowYear year,
  required int seed,
  required bool compact,
}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: meadowFullScreenFade,
      reverseTransitionDuration: meadowFullScreenFade,
      pageBuilder:
          (
            BuildContext routeContext,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) => _FullScreenRoute(
            child: _MeadowFullScreen(
              request: request,
              year: year,
              seed: seed,
              compact: compact,
            ),
          ),
      transitionsBuilder: (
        BuildContext routeContext,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        Widget child,
      ) => FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _FullScreenRoute extends ConsumerStatefulWidget {
  const _FullScreenRoute({required this.child});

  final Widget child;

  @override
  ConsumerState<_FullScreenRoute> createState() => _FullScreenRouteState();
}

class _FullScreenRouteState extends ConsumerState<_FullScreenRoute> {
  void _dismissed() {
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route == null || !route.isActive) {
      return;
    }
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).removeRoute(route);
    }
  }

  void _popped(bool didPop, Object? result) {
    if (!didPop || ref.read(meadowViewStateProvider).fullScreen == null) {
      return;
    }
    ref.read(meadowViewStateProvider.notifier).closeFullScreen();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<MeadowFullScreenRequest?>(
      meadowViewStateProvider.select((MeadowView view) => view.fullScreen),
      (MeadowFullScreenRequest? previous, MeadowFullScreenRequest? next) {
        if (previous != null && next == null) {
          _dismissed();
        }
      },
    );
    return PopScope<Object?>(
      onPopInvokedWithResult: _popped,
      child: DialogHost(
        child: ColoredBox(color: meadowFullScreenBackdrop, child: widget.child),
      ),
    );
  }
}

enum _PictureWay { copy, save }

class _MeadowFullScreen extends ConsumerStatefulWidget {
  const _MeadowFullScreen({
    required this.request,
    required this.year,
    required this.seed,
    required this.compact,
  });

  final MeadowFullScreenRequest request;
  final MeadowYear year;
  final int seed;
  final bool compact;

  @override
  ConsumerState<_MeadowFullScreen> createState() => _MeadowFullScreenState();
}

class _MeadowFullScreenState extends ConsumerState<_MeadowFullScreen>
    with SingleTickerProviderStateMixin {
  late final MeadowDayPlayer _player;
  late int? _hour = widget.request.hourMinutes;
  final GlobalKey<MeadowStageState> _stageKey = GlobalKey<MeadowStageState>(
    debugLabel: 'full screen meadow',
  );
  bool _menuOpen = false;
  bool _seasonOpen = false;
  bool _rendering = false;

  @override
  void initState() {
    super.initState();
    _player = MeadowDayPlayer(vsync: this, onHour: _showHour);
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _showHour(int? minutes) => setState(() => _hour = minutes);

  void _togglePlay(int fromMinutes) {
    setState(() => _player.toggle(fromMinutes));
  }

  void _close() {
    if (ModalRoute.isCurrentOf(context) ?? false) {
      Navigator.of(context).pop();
    }
  }

  void _openMenu() => setState(() {
    _menuOpen = true;
    _seasonOpen = false;
  });

  void _closeMenu() => setState(() => _menuOpen = false);

  void _toggleSeasons() => setState(() {
    _seasonOpen = !_seasonOpen;
    _menuOpen = false;
  });

  void _closeSeasons() => setState(() => _seasonOpen = false);

  void _chooseSeason(SeasonPick pick) {
    _closeSeasons();
    unawaited(saveMeadowSeasonPick(context, ref, pick));
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (_menuOpen) {
        _closeMenu();
      } else if (_seasonOpen) {
        _closeSeasons();
      } else {
        _close();
      }
      return KeyEventResult.handled;
    }
    final HardwareKeyboard keyboard = HardwareKeyboard.instance;
    if (!widget.compact &&
        key == LogicalKeyboardKey.keyF &&
        !keyboard.isMetaPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed) {
      _close();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _sendPicture(
    _PictureWay way, {
    required SkyScene sky,
    required bool morning,
  }) async {
    setState(() {
      _menuOpen = false;
      _rendering = true;
    });
    final MeadowPictureOut out = ref.read(meadowPictureOutProvider);
    final MeadowPictureRenderer renderer = ref.read(
      meadowPictureRendererProvider,
    );
    final MeadowYear year = widget.year;
    String? message;
    try {
      final Uint8List png = await renderer.render(
        year: year,
        seed: widget.seed,
        sky: sky,
        morning: morning,
        growthPoint: widget.request.growthPoint,
        season: _stageKey.currentState?.season,
      );
      message = switch (way) {
        _PictureWay.copy =>
          await out.copyPng(png)
              ? meadowPictureCopiedMessage
              : meadowPictureFailedMessage,
        _PictureWay.save => switch (await out.savePng(
          png,
          meadowPictureFileName(year.year),
        )) {
          PictureSaveOutcome.saved => meadowPictureSavedMessage,
          PictureSaveOutcome.dismissed => null,
          PictureSaveOutcome.failed => meadowPictureFailedMessage,
        },
      };
    } on Exception {
      message = meadowPictureFailedMessage;
    } finally {
      if (mounted) {
        setState(() => _rendering = false);
      }
    }
    if (!mounted || message == null) {
      return;
    }
    showTransientToast(
      context,
      message,
      glyph: message == meadowPictureFailedMessage
          ? IconStickerGlyph.close
          : IconStickerGlyph.check,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool compact = widget.compact;
    final SkyMoment moment = ref.watch(skyTimeProvider);
    final SkyLocation location =
        ref.watch(skyLocationProvider).value ??
        resolveSkyLocation(null, DateTime.now().timeZoneOffset);
    final int? hour = _hour;
    final DateTime instant = hour == null
        ? moment.instant
        : meadowTodayAt(ref.watch(skyClockProvider)(), hour);
    final SkyScene sky = skySceneAt(
      instant,
      location.latitude,
      location.longitude,
    );
    final bool morning =
        sunPosition(instant, location.latitude, location.longitude).azimuth < 0;
    final bool pausesWhenInactive = ref.watch(meadowPausesWhenInactiveProvider);
    final SeasonPick seasonPick = meadowSeasonPickOf(ref);
    final bool playing = _player.playing;
    final String playLabel = playing
        ? meadowFullScreenPauseLabel
        : meadowFullScreenPlayLabel;
    final double rowBottom = compact
        ? MediaQuery.viewPaddingOf(context).bottom + _phoneRowLift
        : _deskRowBottom;
    final double menuBottom = rowBottom + meadowPhoneControlHeight + _menuGap;
    final List<Widget> rows = <Widget>[
      _PictureRow(
        key: meadowCopyImageKey,
        label: meadowCopyImageLabel,
        compact: compact,
        autofocus: !compact,
        onPressed: () =>
            _sendPicture(_PictureWay.copy, sky: sky, morning: morning),
      ),
      _PictureRow(
        key: meadowSavePngKey,
        label: compact ? meadowSavePngLabel : meadowSavePngDialogLabel,
        note: compact ? meadowSavePngNote : null,
        compact: compact,
        onPressed: () =>
            _sendPicture(_PictureWay.save, sky: sky, morning: morning),
      ),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBarsOverColor(sky.skyTop),
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _handleKey,
        child: SharedBackdrop(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MeadowStage(
                key: _stageKey,
                year: widget.year,
                seed: widget.seed,
                sky: sky,
                morning: morning,
                mode: MeadowSceneMode.full,
                compact: compact,
                growthPoint: widget.request.growthPoint,
                glassTips: !compact,
                overlayBottom: compact
                    ? rowBottom + meadowPhoneControlHeight + _overlayGap
                    : null,
                pausesWhenInactive: pausesWhenInactive,
                seasonPick: seasonPick,
                latitude: location.latitude,
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: rowBottom,
                child: Center(
                  child: MeadowChromeBlock(
                    child: Row(
                      key: meadowFullScreenRowKey,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        MeadowGlassButton(
                          key: meadowFullScreenPlayKey,
                          label: playLabel,
                          tooltip: playLabel,
                          width: meadowPhoneControlHeight,
                          onPressed: () =>
                              _togglePlay(hour ?? _minutesOf(moment.instant)),
                          child: GlyphCrossFade(
                            child: CustomPaint(
                              key: ValueKey<bool>(playing),
                              size: const Size.square(13),
                              painter: MeadowPlayGlyphPainter(
                                glyph: playing
                                    ? MeadowPlayGlyph.pause
                                    : MeadowPlayGlyph.play,
                                color: meadowCream,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: _rowGap),
                        MeadowGlassButton(
                          key: meadowSeasonButtonKey,
                          label: meadowSeasonControlLabel(seasonPick),
                          tooltip: meadowSeasonTooltip,
                          width: meadowPhoneControlHeight,
                          selected: _seasonOpen,
                          onPressed: _toggleSeasons,
                          child: MeadowGlyph(
                            color: meadowCream,
                            path: meadowSeasonLeaf,
                            size: 18,
                            stroke: 1.8,
                          ),
                        ),
                        const SizedBox(width: _rowGap),
                        MeadowGlassButton(
                          key: meadowFullScreenSaveKey,
                          label: meadowSavePictureLabel,
                          tooltip: meadowSavePictureLabel,
                          width: meadowPhoneControlHeight,
                          selected: _menuOpen,
                          onPressed: _rendering ? null : _openMenu,
                          child: MeadowGlyph(
                            color: meadowCream,
                            path: meadowCamera,
                            size: 18,
                            stroke: 1.8,
                          ),
                        ),
                        const SizedBox(width: _rowGap),
                        MeadowGlassButton(
                          key: meadowFullScreenCloseKey,
                          label: meadowFullScreenCloseLabel,
                          tooltip: compact
                              ? meadowFullScreenCloseLabel
                              : meadowFullScreenCloseTooltip,
                          width: meadowPhoneControlHeight,
                          onPressed: _close,
                          child: MeadowGlyph(
                            color: meadowCream,
                            path: meadowCross,
                            size: 16,
                            stroke: 2.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_menuOpen && compact)
                Positioned.fill(
                  child: MeadowGlassPopover(
                    key: meadowSaveMenuKey,
                    bottom: menuBottom,
                    onDismiss: _closeMenu,
                    heading: meadowSavePictureHeading,
                    gap: 2,
                    children: rows,
                  ),
                ),
              if (_menuOpen && !compact)
                Positioned.fill(
                  child: _DeskPictureMenu(
                    key: meadowSaveMenuKey,
                    bottom: menuBottom,
                    onDismiss: _closeMenu,
                    heading: meadowSavePictureHeading,
                    children: rows,
                  ),
                ),
              if (_seasonOpen && compact)
                Positioned.fill(
                  child: MeadowGlassPopover(
                    key: meadowSeasonMenuKey,
                    bottom: menuBottom,
                    onDismiss: _closeSeasons,
                    heading: meadowSeasonHeading,
                    children: <Widget>[
                      MeadowSeasonChoices(
                        pick: seasonPick,
                        compact: true,
                        onPick: _chooseSeason,
                      ),
                    ],
                  ),
                ),
              if (_seasonOpen && !compact)
                Positioned.fill(
                  child: _DeskPictureMenu(
                    key: meadowSeasonMenuKey,
                    bottom: menuBottom,
                    onDismiss: _closeSeasons,
                    heading: meadowSeasonHeading,
                    children: <Widget>[
                      MeadowSeasonChoices(
                        pick: seasonPick,
                        compact: false,
                        onPick: _chooseSeason,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeskPictureMenu extends StatelessWidget {
  const _DeskPictureMenu({
    super.key,
    required this.bottom,
    required this.onDismiss,
    required this.heading,
    required this.children,
  });

  final double bottom;
  final VoidCallback onDismiss;
  final String heading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ModalBarrier(
          color: meadowPopoverScrim,
          onDismiss: onDismiss,
          semanticsLabel: meadowPopoverDismissLabel,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: bottom,
          child: Center(
            child: SizedBox(
              width: _deskMenuWidth,
              child: MeadowRise(
                child: MeadowChromeBlock(
                  child: MeadowGlass(
                    key: meadowPopoverKey,
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    padding: const EdgeInsets.all(7),
                    layerBelow: meadowPopoverScrim,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
                          child: Semantics(
                            header: true,
                            child: Text(heading, style: meadowHandStyle(15)),
                          ),
                        ),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PictureRow extends StatelessWidget {
  const _PictureRow({
    super.key,
    required this.label,
    required this.compact,
    required this.onPressed,
    this.note,
    this.autofocus = false,
  });

  final String label;
  final String? note;
  final bool compact;
  final bool autofocus;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.all(
      Radius.circular(compact ? 14 : 12),
    );
    final TextStyle name = compact
        ? const TextStyle(
            fontFamily: TypographyTokens.serif,
            fontSize: 17,
            fontWeight: FontWeight.w500,
            color: meadowCream,
          )
        : meadowSans(13);
    final String? shownNote = note;
    return Pressable(
      label: shownNote == null ? label : '$label, $shownNote',
      onPressed: onPressed,
      autofocus: autofocus,
      surface: FocusRingSurface.dark,
      placement: FocusRingPlacement.edge,
      borderRadius: radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => DecoratedBox(
        decoration: BoxDecoration(
          color: meadowGlassWhite(hovered ? 0.1 : 0),
          borderRadius: radius,
        ),
        child: HoverFill(
          surface: FocusRingSurface.dark,
          hovered: hovered,
          borderRadius: radius,
          child: SizedBox(
            height: compact ? meadowPhoneControlHeight : _deskRowHeight,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: name,
                    ),
                  ),
                  if (shownNote != null)
                    Text(
                      shownNote,
                      maxLines: 1,
                      softWrap: false,
                      style: meadowSans(
                        compact ? 12 : 11,
                        opacity: 0.72,
                        weight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
