import 'package:field_notes/design/icons/meadow_glyphs.dart';
import 'package:material_ui/material_ui.dart';

import 'package:field_notes/app/shell/bottom_bar_shell.dart';
import 'package:field_notes/domain/settings/season_pick.dart';
import 'package:field_notes/features/garden/model/meadow_time_of_day.dart';
import 'package:field_notes/features/garden/widgets/garden_view.dart';
import 'package:field_notes/features/garden/widgets/meadow_details_sheet.dart';
import 'package:field_notes/features/garden/widgets/meadow_dock_fit.dart';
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
const double _backChevronSize = 14;
const double _caretSize = 12;
const double _glyphGap = 6;
const double _yearTextSize = 14;
const EdgeInsets _timePadding = EdgeInsets.symmetric(horizontal: 12);
const double _timeTextSize = 13;
const double _timeCaretGap = 7;
const int _seasonItem = 2;
const int _studyYearItem = 1;

enum _SeasonPlace { dock, raised, overPanel, hidden }

enum _YearForm {
  roomy(sidePadding: 13),
  snug(sidePadding: 9),
  tight(sidePadding: 4),
  bare(sidePadding: 2, showsCaret: false);

  const _YearForm({required this.sidePadding, this.showsCaret = true});

  final double sidePadding;
  final bool showsCaret;
}

class MeadowPhonePage extends StatelessWidget {
  const MeadowPhonePage({super.key, required this.chrome, this.study});

  final MeadowChrome chrome;
  final MeadowStudyParts? study;

  @override
  Widget build(BuildContext context) {
    final MeadowStudyParts? parts = study;
    return MeadowDockFitBuilder(
      gap: meadowPhoneDockGap,
      inset: 2 * meadowPopoverInset,
      items: parts == null
          ? _currentYearDockItems()
          : _pastYearDockItems(parts),
      builder:
          (
            BuildContext context,
            BoxConstraints constraints,
            MeadowDockFit fit,
          ) => _page(
            context,
            height: constraints.maxHeight,
            parts: parts,
            place: _seasonPlace(
              parts,
              dockHolds: parts == null && fit.shows(_seasonItem),
            ),
            yearForm: parts == null
                ? _YearForm.roomy
                : _YearForm.values[fit.formOf(_studyYearItem)!],
          ),
    );
  }

  List<MeadowDockItem> _currentYearDockItems() => <MeadowDockItem>[
    MeadowDockItem(forms: <Widget>[_yearButton()]),
    MeadowDockItem(
      forms: <Widget>[
        Stack(
          children: <Widget>[
            for (final MeadowTimeOfDay time in meadowTimesOfDay)
              _timeButton(time.label),
            _timeButton(meadowCustomTimeLabel),
          ],
        ),
      ],
    ),
    MeadowDockItem(
      forms: <Widget>[_seasonButton(grouped: false)],
      priority: meadowDockGivesWayFirst,
      leaves: true,
    ),
    MeadowDockItem(forms: <Widget>[_detailsButton()]),
    MeadowDockItem(forms: <Widget>[_fullScreenButton()]),
  ];

  List<MeadowDockItem> _pastYearDockItems(
    MeadowStudyParts parts,
  ) => <MeadowDockItem>[
    MeadowDockItem(forms: <Widget>[_backButton()]),
    MeadowDockItem(
      forms: <Widget>[
        for (final _YearForm form in _YearForm.values) _yearButton(form: form),
      ],
    ),
    MeadowDockItem(forms: <Widget>[parts.replayProbe]),
    MeadowDockItem(forms: <Widget>[_detailsButton()]),
    MeadowDockItem(forms: <Widget>[_fullScreenButton()]),
  ];

  _SeasonPlace _seasonPlace(
    MeadowStudyParts? parts, {
    required bool dockHolds,
  }) {
    if (chrome.stepper != null) {
      return _SeasonPlace.hidden;
    }
    if (dockHolds) {
      return _SeasonPlace.dock;
    }
    if (chrome.detailsOpen) {
      return _SeasonPlace.hidden;
    }
    return parts == null ? _SeasonPlace.raised : _SeasonPlace.overPanel;
  }

  Widget _page(
    BuildContext context, {
    required double height,
    required MeadowStudyParts? parts,
    required _SeasonPlace place,
    required _YearForm yearForm,
  }) {
    final MediaQueryData media = MediaQuery.of(context);
    final double header = media.padding.top;
    final double gesture = media.viewPadding.bottom;
    final double dockBottom = meadowPhoneDockBottom(media);
    final Widget? stepper = chrome.stepper;
    final Widget? corner = parts == null ? chrome.corner : null;
    final double overlayBottom =
        dockBottom +
        meadowPhoneOverlayLift +
        (place == _SeasonPlace.raised ? meadowPhoneSeasonRise : 0);
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        const ColoredBox(color: meadowLoadingBackdrop),
        Positioned.fill(child: chrome.scene(overlayBottom: overlayBottom)),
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
                if (place == _SeasonPlace.overPanel) ...<Widget>[
                  _raisedSeasonButton(),
                  const SizedBox(height: meadowPhoneDockGap),
                ],
                parts.panel,
              ],
            ),
          ),
        if (place == _SeasonPlace.raised)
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
          child:
              stepper ??
              _dock(
                parts,
                seasonInDock: place == _SeasonPlace.dock,
                yearForm: yearForm,
              ),
        ),
        if (chrome.popover != MeadowPopover.none)
          Positioned.fill(
            child: _popover(context, dockBottom: dockBottom, height: height),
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
  }

  void _toggle(MeadowPopover popover) => chrome.onPopover(
    chrome.popover == popover ? MeadowPopover.none : popover,
  );

  Widget _seasonButton({required bool grouped, Key? key}) => MeadowGlassButton(
    key: key,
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
    child: MeadowChromeBlock(
      child: _seasonButton(grouped: false, key: meadowSeasonButtonKey),
    ),
  );

  Widget _backButton({Key? key, bool grouped = false}) => MeadowGlassButton(
    key: key,
    grouped: grouped,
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
  );

  Widget _yearButton({
    Key? key,
    bool grouped = false,
    _YearForm form = _YearForm.roomy,
  }) {
    final Widget year = Text(
      '${chrome.year.year}',
      maxLines: 1,
      softWrap: false,
      style: meadowSans(_yearTextSize),
    );
    return MeadowGlassButton(
      key: key,
      grouped: grouped,
      label: meadowYearPickerLabel,
      value: '${chrome.year.year}',
      selected: chrome.popover == MeadowPopover.year,
      onPressed: () => _toggle(MeadowPopover.year),
      padding: EdgeInsets.symmetric(horizontal: form.sidePadding),
      child: form.showsCaret
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                year,
                const SizedBox(width: _glyphGap),
                MeadowGlyph(
                  path: meadowCaretDown,
                  size: _caretSize,
                  color: meadowCream,
                  stroke: 2.4,
                ),
              ],
            )
          : FittedBox(fit: BoxFit.scaleDown, child: year),
    );
  }

  Widget _timeButton(
    String label, {
    Key? key,
    bool grouped = false,
    bool fills = false,
  }) => MeadowGlassButton(
    key: key,
    grouped: grouped,
    label: meadowTimeButtonLabel,
    value: label,
    selected: chrome.popover == MeadowPopover.time,
    onPressed: () => _toggle(MeadowPopover.time),
    padding: _timePadding,
    child: Row(
      mainAxisSize: fills ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Flexible(
          child: Text(
            label,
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
          color: meadowCream,
          stroke: 2.4,
        ),
      ],
    ),
  );

  Widget _detailsButton({Key? key, bool grouped = false}) => MeadowGlassButton(
    key: key,
    grouped: grouped,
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
  );

  Widget _fullScreenButton({Key? key, bool grouped = false}) =>
      MeadowGlassButton(
        key: key,
        grouped: grouped,
        label: meadowFullScreenLabel,
        tooltip: meadowFullScreenLabel,
        width: meadowPhoneControlHeight,
        onPressed: chrome.onFullScreen,
        child: MeadowGlyph(
          color: meadowCream,
          path: meadowExpandCorners,
          size: 16,
        ),
      );

  Widget _dock(
    MeadowStudyParts? parts, {
    required bool seasonInDock,
    required _YearForm yearForm,
  }) {
    final Widget yearButton = _yearButton(
      key: meadowYearPickerButtonKey,
      grouped: true,
      form: yearForm,
    );
    final bool study = parts != null;
    final List<Widget> buttons = <Widget>[
      if (study) _backButton(key: meadowThisYearButtonKey, grouped: true),
      if (yearForm == _YearForm.bare)
        Flexible(child: yearButton)
      else
        yearButton,
      if (parts != null)
        parts.replay
      else
        Expanded(
          child: _timeButton(
            chrome.timeLabel,
            key: meadowTimeButtonKey,
            grouped: true,
            fills: true,
          ),
        ),
      if (seasonInDock)
        _seasonButton(grouped: true, key: meadowSeasonButtonKey),
      _detailsButton(key: meadowDetailsButtonKey, grouped: true),
      _fullScreenButton(key: meadowFullScreenButtonKey, grouped: true),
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
