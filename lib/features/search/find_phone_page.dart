import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/motion/motion_tokens.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/day_detail/show_day_detail.dart';
import 'package:field_notes/features/today/today_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'find_filter.dart';
import 'find_pick_chip.dart';
import 'find_picks_summary.dart';
import 'find_results_list.dart';
import 'find_session.dart';
import 'find_zero_line.dart';

const String findEyebrow = 'search';
const String findTitle = 'Find a day';
const String findFieldName = 'Search your logs';
const String findClearSearchName = 'Clear search';
const String findWhatToLookFor = 'what to look for';
const String findNoLongerMatchLine = 'No logs match these picks any more.';
const String findKeepPicksLabel = 'Keep the picks';

const PageHeader findPageHeader = PageHeader(
  eyebrow: findEyebrow,
  title: findTitle,
);

const ValueKey<String> findMoodsRowKey = ValueKey<String>('find-moods-row');
const ValueKey<String> findKindsRowKey = ValueKey<String>('find-kinds-row');
const ValueKey<String> findFilterTrayKey = ValueKey<String>('find-filter-tray');
const ValueKey<String> findPicksBarKey = ValueKey<String>('find-picks-bar');
const ValueKey<String> findShowButtonKey = ValueKey<String>('find-show-button');
const ValueKey<String> findFieldKey = ValueKey<String>('find-field');
const ValueKey<String> findClearSearchKey = ValueKey<String>(
  'find-clear-search',
);
const ValueKey<String> findSheetKey = ValueKey<String>('find-sheet');
const ValueKey<String> findNoLongerMatchKey = ValueKey<String>(
  'find-no-longer-match',
);

const double _pageInset = 14;
const double _headerGap = 6;
const double _trayGap = 6;
const double _picksBarGap = 2;
const double _sheetBottomGap = 22;
const double _rowGap = 8;
const double _chipSpacing = 10;
const double _fieldGap = 12;
const double _showGap = 10;
const double _showHeight = 48;
const double _fieldHeight = 52;
const double _fieldTextSize = 15;
const double _fieldIconSize = 18;
const double _fieldIconGap = 10;
const double _clearFace = 36;
const double _clearIconSize = 14;
const double _picksBarRadius = Shapes.radiusLg;
const EdgeInsets _picksBarPadding = EdgeInsets.symmetric(
  horizontal: 18,
  vertical: 14,
);
const int _phoneCrowdLimit = 2;
const double _sheetTopPadding = 6;

const Color _darkDimScrim = Color(0x73000000);

Color findDimScrim(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? _darkDimScrim
    : phoneSheetBarrierColor;

String findShowLabel(FindPicks chosen, FindResults? found) {
  if (chosen.isEmpty || found == null) {
    return 'Show logs';
  }
  return switch (found.logCount) {
    0 => 'Nothing matches',
    1 => 'Show 1 log',
    final int count => 'Show $count logs',
  };
}

bool findCanShow(FindPicks chosen, FindResults? found) =>
    !chosen.isEmpty && found != null && !found.isEmpty;

bool findNothingMatches(FindPicks chosen, FindResults? found) =>
    !chosen.isEmpty && found != null && found.isEmpty;

void findOpenLog(BuildContext context, FindResults results, String entryId) {
  for (final FindLog log in results.logs) {
    if (log.entry.id == entryId) {
      showDayDetail(context, date: log.day.date, focusEntryId: entryId);
      return;
    }
  }
}

const double _fieldFaceInset = 1;
const double _fieldTextLine = 22;

class FindWordsField extends ConsumerStatefulWidget {
  const FindWordsField({
    super.key,
    required this.onSubmitted,
    this.height = _fieldHeight,
    this.autofocus = false,
  });

  final VoidCallback onSubmitted;
  final double height;
  final bool autofocus;

  @override
  ConsumerState<FindWordsField> createState() => _FindWordsFieldState();
}

class _FindWordsFieldState extends ConsumerState<FindWordsField> {
  late final TextEditingController _controller = TextEditingController(
    text: ref.read(findSessionProvider).chosen.words,
  );

  final FocusNode _focus = FocusNode(debugLabel: findFieldName);

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _follow(String words) {
    if (_controller.text != words) {
      _controller.value = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(
      findSessionProvider.select(
        (FindSessionState state) => state.chosen.words,
      ),
      (String? previous, String next) => _follow(next),
    );
    final String words = ref.watch(
      findSessionProvider.select(
        (FindSessionState state) => state.chosen.words,
      ),
    );
    final FieldNotesColors colors = context.colors;
    final TextStyle inputStyle = context.textStyles.bodySans.copyWith(
      fontSize: _fieldTextSize,
    );
    final FindSession session = ref.read(findSessionProvider.notifier);
    final double textPadding = math.max(
      0,
      (widget.height - 2 * _fieldFaceInset - _fieldTextLine) / 2,
    );
    return ListenableBuilder(
      listenable: _focus,
      builder: (BuildContext context, Widget? field) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.fromBorderSide(
            BorderSide(
              color: _focus.hasFocus ? Palette.coral : colors.line,
              width: Shapes.outlineWidth,
            ),
          ),
          borderRadius: const BorderRadius.all(
            Radius.circular(Shapes.radiusControl),
          ),
        ),
        child: field,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardLight,
          borderRadius: const BorderRadius.all(
            Radius.circular(Shapes.radiusControl),
          ),
          boxShadow: context.shadows.chip,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.height),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
            child: Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    Icons.search,
                    size: _fieldIconSize,
                    color: colors.mutedDeep,
                  ),
                ),
                const SizedBox(width: _fieldIconGap),
                Expanded(
                  child: Semantics(
                    label: findFieldName,
                    child: TextField(
                      key: findFieldKey,
                      controller: _controller,
                      focusNode: _focus,
                      autofocus: widget.autofocus,
                      style: inputStyle,
                      textInputAction: TextInputAction.search,
                      textAlignVertical: TextAlignVertical.center,
                      onChanged: session.setWords,
                      onSubmitted: (String _) => widget.onSubmitted(),
                      decoration: InputDecoration(
                        hint: ExcludeSemantics(
                          child: Text(
                            findFieldName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: inputStyle.copyWith(
                              color: colors.placeholder,
                            ),
                          ),
                        ),
                        isCollapsed: true,
                        contentPadding: EdgeInsets.symmetric(
                          vertical: textPadding,
                        ),
                        constraints: BoxConstraints(
                          minHeight: widget.height - 2 * _fieldFaceInset,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                if (words.isNotEmpty)
                  _ClearSearchButton(onPressed: () => session.setWords(''))
                else
                  const SizedBox(width: _fieldIconGap),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ClearSearchButton extends StatelessWidget {
  const _ClearSearchButton({required this.onPressed});

  final VoidCallback onPressed;

  static const BorderRadius _radius = BorderRadius.all(
    Radius.circular(_clearFace / 2),
  );

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return Pressable(
      key: findClearSearchKey,
      label: findClearSearchName,
      tooltip: findClearSearchName,
      onPressed: onPressed,
      borderRadius: _radius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => MinTarget.icon(
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: HoverFill(
            hovered: hovered,
            borderRadius: _radius,
            position: DecorationPosition.background,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.ink08,
                borderRadius: _radius,
              ),
              child: SizedBox.square(
                dimension: _clearFace,
                child: Icon(
                  Icons.close,
                  size: _clearIconSize,
                  color: colors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FindShowButton extends ConsumerWidget {
  const FindShowButton({super.key, required this.onShow});

  final VoidCallback onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindPicks chosen = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.chosen),
    );
    final FindResults? found = ref.watch(findChosenResultsProvider).value;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _showHeight),
      child: StickerButton(
        key: findShowButtonKey,
        label: findShowLabel(chosen, found),
        onPressed: findCanShow(chosen, found) ? onShow : null,
      ),
    );
  }
}

class FindClearChosenButton extends ConsumerWidget {
  const FindClearChosenButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Pressable(
      label: findClearAllLabel,
      onPressed: ref.read(findSessionProvider.notifier).clearChosen,
      borderRadius: const BorderRadius.all(Radius.circular(Shapes.radiusCell)),
      child: MinTarget(
        child: Center(
          widthFactor: 1,
          child: Text(
            findClearAllLabel,
            style: context.textStyles.buttonSans.copyWith(
              color: context.colors.accentInk,
            ),
          ),
        ),
      ),
    );
  }
}

class FindPhonePage extends ConsumerStatefulWidget {
  const FindPhonePage({super.key});

  @override
  ConsumerState<FindPhonePage> createState() => _FindPhonePageState();
}

class _FindPhonePageState extends ConsumerState<FindPhonePage> {
  Future<void> _change() async {
    final FindSession session = ref.read(findSessionProvider.notifier);
    session.startChanging();
    final bool? applied = await showPhoneSheet<bool>(
      context,
      barrierLabel: findKeepPicksLabel,
      barrierColor: findDimScrim(context),
      builder: (BuildContext sheetContext) => const _FilterSheet(),
    );
    if (!mounted || applied == true) {
      return;
    }
    if (ref.read(findSessionProvider).mode == FindMode.changing) {
      session.cancelChanging();
    }
  }

  @override
  Widget build(BuildContext context) {
    final FindMode mode = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.mode),
    );
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double insetBottom =
        padding.bottom + MediaQuery.viewInsetsOf(context).bottom;
    final Widget header = Padding(
      padding: EdgeInsets.fromLTRB(
        _pageInset,
        padding.top + _headerGap,
        _pageInset,
        0,
      ),
      child: findPageHeader,
    );
    if (mode == FindMode.opening) {
      return Padding(
        padding: EdgeInsets.only(bottom: insetBottom + _trayGap),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints room) =>
              SingleChildScrollView(
                reverse: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: room.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[header, const _FilterTray()],
                  ),
                ),
              ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        header,
        const Expanded(child: _PhoneResults()),
        Padding(
          padding: EdgeInsets.fromLTRB(
            _pageInset,
            _rowGap,
            _pageInset,
            insetBottom + _picksBarGap,
          ),
          child: _PicksBar(onChange: _change),
        ),
      ],
    );
  }
}

class _PhoneResults extends ConsumerWidget {
  const _PhoneResults();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindSessionState state = ref.watch(findSessionProvider);
    final FindResults? results = ref.watch(findAppliedResultsProvider).value;
    final DateTime today = ref.watch(todayClockProvider)();
    if (results == null) {
      return const SizedBox.shrink();
    }
    if (results.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(_pageInset, 24, _pageInset, 0),
        child: Text(
          findNoLongerMatchLine,
          key: findNoLongerMatchKey,
          style: context.textStyles.bodySans.copyWith(
            color: context.colors.mutedDeep,
          ),
        ),
      );
    }
    final FindSession session = ref.read(findSessionProvider.notifier);
    return FindResultsList(
      results: results,
      words: state.applied.words,
      today: today,
      sort: state.sort,
      onSort: session.setSort,
      onClearAll: session.clearAll,
      onOpenLog: (String id) => findOpenLog(context, results, id),
      headerScrollsWithList: true,
      padding: const EdgeInsets.fromLTRB(_pageInset, 10, _pageInset, 12),
    );
  }
}

class _PicksBar extends ConsumerWidget {
  const _PicksBar({required this.onChange});

  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindPicks applied = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.applied),
    );
    final FieldNotesColors colors = context.colors;
    const BorderRadius radius = BorderRadius.all(
      Radius.circular(_picksBarRadius),
    );
    return DecoratedBox(
      key: findPicksBarKey,
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.fromBorderSide(
          BorderSide(color: colors.line, width: Shapes.outlineWidth),
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardLight,
          borderRadius: radius,
          boxShadow: context.shadows.emphasis,
        ),
        child: FindPicksSummary(
          picks: applied,
          crowdLimit: _phoneCrowdLimit,
          onChange: onChange,
          padding: _picksBarPadding,
          borderRadius: radius,
        ),
      ),
    );
  }
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final EdgeInsets padding = MediaQuery.paddingOf(context);
    final double bottom =
        padding.bottom +
        MediaQuery.viewInsetsOf(context).bottom +
        _sheetBottomGap;
    return Padding(
      padding: EdgeInsets.only(top: padding.top + phoneSheetTopClearance),
      child: DecoratedBox(
        key: findSheetKey,
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: colors.line, width: Shapes.outlineWidth),
          ),
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(Shapes.radiusSheet),
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.cardWarm,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Shapes.radiusSheet),
            ),
          ),
          child: Padding(
            padding: EdgeInsets.only(top: _sheetTopPadding, bottom: bottom),
            child: SingleChildScrollView(
              reverse: true,
              child: _FilterTray(
                onShown: () => Navigator.of(context).pop(true),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterTray extends ConsumerWidget {
  const _FilterTray({this.onShown});

  final VoidCallback? onShown;

  void _show(BuildContext context, WidgetRef ref) {
    ref.read(findSessionProvider.notifier).show();
    if (ref.read(findSessionProvider).mode != FindMode.results) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    onShown?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final FindPicks chosen = ref.watch(
      findSessionProvider.select((FindSessionState state) => state.chosen),
    );
    final FindResults? found = ref.watch(findChosenResultsProvider).value;
    final FindAvailability availability =
        ref.watch(findChipAvailabilityProvider).value ?? FindAvailability.all;
    final FindSession session = ref.read(findSessionProvider.notifier);
    return Column(
      key: findFilterTrayKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _pageInset),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  findWhatToLookFor,
                  style: context.textStyles.sectionHeaderAccent,
                ),
              ),
              if (!chosen.isEmpty)
                const FindClearChosenButton()
              else
                const MinTarget(child: SizedBox.shrink()),
            ],
          ),
        ),
        Padding(
          key: findKindsRowKey,
          padding: const EdgeInsets.symmetric(horizontal: _pageInset),
          child: Wrap(
            spacing: _chipSpacing,
            children: <Widget>[
              for (final EntryType kind in EntryType.values)
                PickChip.kind(
                  kind,
                  picked: chosen.kinds.contains(kind),
                  available: availability.isKindAvailable(kind),
                  onToggle: () => session.toggleKind(kind),
                ),
            ],
          ),
        ),
        const SizedBox(height: _rowGap),
        _MoodsRow(chosen: chosen, availability: availability),
        if (findNothingMatches(chosen, found))
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _pageInset,
              _fieldGap,
              _pageInset,
              0,
            ),
            child: FindZeroLine(picks: chosen, onRemove: session.removeChosen),
          ),
        const SizedBox(height: _fieldGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _pageInset),
          child: FindWordsField(onSubmitted: () => _show(context, ref)),
        ),
        const SizedBox(height: _showGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _pageInset),
          child: FindShowButton(onShow: () => _show(context, ref)),
        ),
      ],
    );
  }
}

class _MoodsRow extends ConsumerStatefulWidget {
  const _MoodsRow({required this.chosen, required this.availability});

  final FindPicks chosen;
  final FindAvailability availability;

  @override
  ConsumerState<_MoodsRow> createState() => _MoodsRowState();
}

class _MoodsRowState extends ConsumerState<_MoodsRow> {
  final ScrollController _row = ScrollController();
  final Map<Mood, GlobalKey> _chipKeys = <Mood, GlobalKey>{
    for (final Mood mood in moodOrder) mood: GlobalKey(debugLabel: mood.id),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (Duration _) => _openAtFirstPickedMood(),
    );
  }

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  void _openAtFirstPickedMood() {
    final int first = moodOrder.indexWhere(widget.chosen.moods.contains);
    if (!mounted || first < 0) {
      return;
    }
    _revealWithinRow(moodOrder[math.max(0, first - 1)]);
  }

  void _toggle(Mood mood) {
    ref.read(findSessionProvider.notifier).toggleMood(mood);
    final Duration duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : Motion.press;
    for (final ScrollPositionAlignmentPolicy policy
        in <ScrollPositionAlignmentPolicy>[
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
      _revealWithinRow(mood, duration: duration, alignmentPolicy: policy);
    }
  }

  void _revealWithinRow(
    Mood mood, {
    Duration duration = Duration.zero,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
  }) {
    final RenderObject? chip = _chipKeys[mood]?.currentContext
        ?.findRenderObject();
    if (chip == null || !chip.attached || !_row.hasClients) {
      return;
    }
    _row.position.ensureVisible(
      chip,
      duration: duration,
      alignmentPolicy: alignmentPolicy,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: const <PointerDeviceKind>{
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.trackpad,
          PointerDeviceKind.stylus,
        },
        scrollbars: false,
      ),
      child: SingleChildScrollView(
        key: findMoodsRowKey,
        controller: _row,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: _pageInset),
        child: Row(
          spacing: _chipSpacing,
          children: <Widget>[
            for (final Mood mood in moodOrder)
              KeyedSubtree(
                key: _chipKeys[mood],
                child: PickChip.mood(
                  mood,
                  picked: widget.chosen.moods.contains(mood),
                  available: widget.availability.isMoodAvailable(mood),
                  onToggle: () => _toggle(mood),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
