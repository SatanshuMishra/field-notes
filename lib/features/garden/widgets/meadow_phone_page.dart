import 'dart:math' as math;

import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:material_ui/material_ui.dart';

import 'package:field_notes/app/shell/bottom_bar_shell.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/model/meadow_time_of_day.dart';
import 'package:field_notes/features/garden/widgets/garden_header.dart';
import 'package:field_notes/features/garden/widgets/garden_view.dart';
import 'package:field_notes/features/garden/widgets/meadow_details_sheet.dart';
import 'package:field_notes/features/garden/widgets/meadow_glass_popover.dart';
import 'package:field_notes/features/garden/widgets/meadow_header.dart';
import 'package:field_notes/features/garden/widgets/meadow_study_controls.dart';
import 'package:field_notes/features/garden/widgets/meadow_year_picker.dart';
import 'package:field_notes/features/garden/widgets/next_year_widgets.dart';

const double meadowPhoneTitleInset = 18;
const double meadowPhoneTitleDrop = 12;
const double meadowPhoneScrimDepth = 150;
const double meadowPhoneDockGap = 8;
const double meadowPhoneSeasonRise =
    meadowPhoneControlHeight + meadowPhoneDockGap;
const String meadowTimeHeading = 'time of day';

const double _titleLift = 6;
const double _cornerGap = 12;
const double _cornerNudge = 4;
const EdgeInsets _yearPadding = EdgeInsets.symmetric(horizontal: 13);
const double _backChevronSize = 14;
const double _caretSize = 12;
const double _glyphGap = 6;
const double _yearTextSize = 14;
const EdgeInsets _timePadding = EdgeInsets.symmetric(horizontal: 12);
const double _timeTextSize = 13;
const double _timeCaretGap = 7;
const double _roomSlack = 2;
const int _roundButtonsBesideSeason = 2;

bool meadowPhoneDockHoldsSeason(BuildContext context, {required int year}) {
  final double dock = MediaQuery.sizeOf(context).width - 2 * meadowPopoverInset;
  final double yearPill =
      meadowLabelWidth(context, text: '$year', fontSize: _yearTextSize) +
      _yearPadding.horizontal +
      _glyphGap +
      _caretSize;
  final double widestTime =
      <String>[
            for (final MeadowTimeOfDay time in meadowTimesOfDay) time.label,
            meadowCustomTimeLabel,
          ]
          .map(
            (String label) =>
                meadowLabelWidth(context, text: label, fontSize: _timeTextSize),
          )
          .reduce(math.max);
  final double timePill =
      widestTime + _timePadding.horizontal + _timeCaretGap + _caretSize;
  const double rounds =
      (_roundButtonsBesideSeason + 1) * meadowPhoneControlHeight +
      (_roundButtonsBesideSeason + 2) * meadowPhoneDockGap;
  return dock - yearPill - rounds >= timePill + _roomSlack;
}

double meadowPhoneOverlayBottom(
  BuildContext context, {
  required int year,
  required bool current,
}) {
  final double bottom =
      meadowPhoneDockBottom(MediaQuery.of(context)) + meadowPhoneOverlayLift;
  return current && !meadowPhoneDockHoldsSeason(context, year: year)
      ? bottom + meadowPhoneSeasonRise
      : bottom;
}

class MeadowPhonePage extends StatelessWidget {
  const MeadowPhonePage({super.key, required this.chrome, this.study});

  final MeadowChrome chrome;
  final MeadowStudyParts? study;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double header = media.padding.top;
    final double gesture = media.viewPadding.bottom;
    final double dockBottom = meadowPhoneDockBottom(media);
    final MeadowStudyParts? parts = study;
    final Widget? stepper = chrome.stepper;
    final Widget? corner = parts == null ? chrome.corner : null;
    final bool raisedSeasonShows = !chrome.detailsOpen;
    final bool seasonInDock =
        parts == null &&
        meadowPhoneDockHoldsSeason(context, year: chrome.year.year);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double height = constraints.maxHeight;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const ColoredBox(color: meadowLoadingBackdrop),
            Positioned.fill(child: chrome.scene),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: header + meadowPhoneScrimDepth,
              child: const IgnorePointer(child: MeadowScrim()),
            ),
            Positioned(
              key: meadowTitleBlockKey,
              left: meadowPhoneTitleInset,
              right:
                  meadowPhoneTitleInset +
                  (corner == null ? 0 : yearCircleSize + _cornerGap),
              top: header + meadowPhoneTitleDrop + _titleLift,
              child: IgnorePointer(child: chrome.header),
            ),
            if (corner != null && chrome.popover == MeadowPopover.none)
              Positioned(
                top: header + meadowPhoneTitleDrop - _cornerNudge,
                right: meadowPhoneTitleInset - _cornerNudge,
                child: corner,
              ),
            if (parts != null && stepper == null)
              Positioned(
                left: meadowPopoverInset,
                right: meadowPopoverInset,
                bottom: dockBottom + meadowPhoneOverlayLift,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (raisedSeasonShows) ...<Widget>[
                      _raisedSeasonButton(),
                      const SizedBox(height: meadowPhoneDockGap),
                    ],
                    parts.panel,
                  ],
                ),
              ),
            if (parts == null &&
                !seasonInDock &&
                raisedSeasonShows &&
                stepper == null)
              Positioned(
                left: meadowPopoverInset,
                right: meadowPopoverInset,
                bottom: dockBottom + meadowPhoneOverlayLift,
                child: _raisedSeasonButton(),
              ),
            Positioned(
              left: meadowPopoverInset,
              right: meadowPopoverInset,
              bottom: dockBottom,
              child: stepper ?? _dock(parts, seasonInDock: seasonInDock),
            ),
            if (chrome.popover != MeadowPopover.none)
              Positioned.fill(
                child: _popover(
                  context,
                  dockBottom: dockBottom,
                  height: height,
                ),
              ),
            if (chrome.detailsOpen)
              Positioned(
                left: 0,
                right: 0,
                bottom: gesture,
                child: MeadowDetailsSheet(
                  maxHeight: height * meadowDetailsSheetShare,
                  bottomPadding: phoneBottomBarZone,
                  child: chrome.details,
                ),
              ),
          ],
        );
      },
    );
  }

  void _toggle(MeadowPopover popover) => chrome.onPopover(
    chrome.popover == popover ? MeadowPopover.none : popover,
  );

  Widget _seasonButton({required bool grouped}) => MeadowGlassButton(
    key: meadowSeasonButtonKey,
    grouped: grouped,
    label: meadowSeasonControlLabel(chrome.seasonPick),
    tooltip: meadowSeasonTooltip,
    selected: chrome.popover == MeadowPopover.season,
    width: meadowPhoneControlHeight,
    onPressed: () => _toggle(MeadowPopover.season),
    child: MeadowGlyph(
      color: meadowCream,
      path: meadowSeasonLeaf,
      size: 18,
      stroke: 1.8,
    ),
  );

  Widget _raisedSeasonButton() => Align(
    alignment: Alignment.centerRight,
    child: MeadowChromeBlock(child: _seasonButton(grouped: false)),
  );

  Widget _dock(MeadowStudyParts? parts, {required bool seasonInDock}) {
    final bool study = parts != null;
    final Color ink = meadowCream;
    final List<Widget> buttons = <Widget>[
      if (study)
        MeadowGlassButton(
          key: meadowThisYearButtonKey,
          grouped: true,
          label: meadowBackCompactLabel,
          tooltip: meadowBackCompactLabel,
          width: meadowPhoneControlHeight,
          onPressed: chrome.onBack,
          child: MeadowGlyph(
            color: meadowCream,
            path: meadowBackChevron,
            size: _backChevronSize,
            stroke: 2.4,
          ),
        ),
      MeadowGlassButton(
        key: meadowYearPickerButtonKey,
        grouped: true,
        label: meadowYearPickerLabel,
        value: '${chrome.year.year}',
        selected: chrome.popover == MeadowPopover.year,
        onPressed: () => _toggle(MeadowPopover.year),
        padding: _yearPadding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '${chrome.year.year}',
              maxLines: 1,
              softWrap: false,
              style: meadowSans(_yearTextSize),
            ),
            const SizedBox(width: _glyphGap),
            MeadowGlyph(
              path: meadowCaretDown,
              size: _caretSize,
              color: ink,
              stroke: 2.4,
            ),
          ],
        ),
      ),
      if (parts != null)
        parts.replay
      else
        Expanded(
          child: MeadowGlassButton(
            key: meadowTimeButtonKey,
            grouped: true,
            label: meadowTimeButtonLabel,
            value: chrome.timeLabel,
            selected: chrome.popover == MeadowPopover.time,
            onPressed: () => _toggle(MeadowPopover.time),
            padding: _timePadding,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Flexible(
                  child: Text(
                    chrome.timeLabel,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: meadowSans(_timeTextSize),
                  ),
                ),
                const SizedBox(width: _timeCaretGap),
                MeadowGlyph(
                  path: meadowCaretDown,
                  size: _caretSize,
                  color: ink,
                  stroke: 2.4,
                ),
              ],
            ),
          ),
        ),
      if (seasonInDock) _seasonButton(grouped: true),
      MeadowGlassButton(
        key: meadowDetailsButtonKey,
        grouped: true,
        label: meadowDetailsLabel,
        tooltip: meadowDetailsLabel,
        selected: chrome.detailsOpen,
        width: meadowPhoneControlHeight,
        onPressed: chrome.onDetails,
        child: MeadowGlyph(
          color: meadowCream,
          path: meadowFourSquares,
          size: 18,
          stroke: 1.8,
        ),
      ),
      MeadowGlassButton(
        key: meadowFullScreenButtonKey,
        grouped: true,
        label: meadowFullScreenLabel,
        tooltip: meadowFullScreenLabel,
        width: meadowPhoneControlHeight,
        onPressed: chrome.onFullScreen,
        child: MeadowGlyph(
          color: meadowCream,
          path: meadowExpandCorners,
          size: 16,
        ),
      ),
    ];
    return MeadowChromeBlock(
      child: _MeadowDockGroup(
        child: Row(
          key: meadowDockKey,
          mainAxisAlignment: study
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: <Widget>[
            for (int index = 0; index < buttons.length; index++) ...<Widget>[
              if (index > 0) const SizedBox(width: meadowPhoneDockGap),
              buttons[index],
            ],
          ],
        ),
      ),
    );
  }

  Widget _popover(
    BuildContext context, {
    required double dockBottom,
    required double height,
  }) {
    void close() => chrome.onPopover(MeadowPopover.none);
    if (chrome.popover == MeadowPopover.year) {
      return MeadowGlassPopover(
        bottom: dockBottom + meadowPopoverLift,
        onDismiss: close,
        heading: meadowYearPickerHeading,
        maxHeight: height * meadowPopoverMaxShare,
        children: <Widget>[
          MeadowYearList(
            years: chrome.years,
            openYear: chrome.year.year,
            compact: true,
            nextYear: chrome.nextYear?.closingFirst(close),
            onPick: (int year) {
              close();
              chrome.onPickYear(year);
            },
          ),
        ],
      );
    }
    if (chrome.popover == MeadowPopover.season) {
      return MeadowGlassPopover(
        bottom: dockBottom + meadowPopoverLift,
        onDismiss: close,
        heading: meadowSeasonHeading,
        children: <Widget>[
          MeadowSeasonChoices(
            pick: chrome.seasonPick,
            compact: true,
            onPick: (SeasonPick pick) => chrome.onSeasonPick?.call(pick),
          ),
        ],
      );
    }
    final MeadowTimeOfDay? current = meadowTimeOfDayAt(chrome.shownMinutes);
    return MeadowGlassPopover(
      bottom: dockBottom + meadowPopoverLift,
      onDismiss: close,
      heading: meadowTimeHeading,
      gap: 2,
      children: <Widget>[
        for (final MeadowTimeOfDay time in meadowTimesOfDay)
          MeadowTimeRow(
            label: time.label,
            sub: time.sub,
            compact: true,
            selected: time == current,
            onPressed: () => chrome.onTime(time),
          ),
      ],
    );
  }
}

class _MeadowDockGroup extends StatefulWidget {
  const _MeadowDockGroup({required this.child});

  final Widget child;

  @override
  State<_MeadowDockGroup> createState() => _MeadowDockGroupState();
}

class _MeadowDockGroupState extends State<_MeadowDockGroup> {
  final BackdropKey _backdropKey = BackdropKey();

  @override
  Widget build(BuildContext context) {
    return BackdropGroup(
      backdropKey: _backdropKey,
      child: MeadowDockShadows(child: widget.child),
    );
  }
}
