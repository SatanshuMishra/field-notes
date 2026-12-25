import 'package:field_notes/design/flowers/flowers.dart';
import 'package:field_notes/design/format/clock_format.dart';
import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/design/widgets/anchored_dropdown.dart';
import 'package:field_notes/design/widgets/widgets.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/day_detail/day_detail_heading.dart';
import 'package:field_notes/features/entry_cards/compact/log_preview.dart';
import 'package:field_notes/features/entry_cards/util/duration_format.dart';
import 'package:material_ui/material_ui.dart';

import 'find_filter.dart';

const int findResultsPageSize = 30;

const ValueKey<String> findResultsScrollKey = ValueKey<String>(
  'find-results-scroll',
);
const ValueKey<String> findEmptyMoodKey = ValueKey<String>('find-empty-mood');

ValueKey<String> findResultRowKey(String entryId) =>
    ValueKey<String>('find-result-row-$entryId');

String findCountLine(int logCount, int dayCount) =>
    '$logCount ${logCount == 1 ? 'log' : 'logs'} on '
    '$dayCount ${dayCount == 1 ? 'day' : 'days'}';

String findEndLine(int logCount) =>
    logCount == 1 ? 'that’s the only one' : 'that’s all $logCount';

String findLoadingLine(FindSort sort) => switch (sort) {
  FindSort.newestFirst => 'loading older logs',
  FindSort.oldestFirst => 'loading newer logs',
};

String findSortLabel(FindSort sort) => switch (sort) {
  FindSort.newestFirst => 'newest first',
  FindSort.oldestFirst => 'oldest first',
};

String findSortChoiceLabel(FindSort sort) => switch (sort) {
  FindSort.newestFirst => 'Newest first',
  FindSort.oldestFirst => 'Oldest first',
};

const String findClearAllLabel = 'clear all';

const double _loadAheadExtent = 320;
const double _headerGap = 12;
const double _leadingGap = 20;
const double _flowerExtent = 26;
const double _flowerColumn = 36;
const double _groupGap = 14;
const double _headingToRows = 2;
const double _rowGap = 6;
const double _rowPadding = 6;
const double _stampToLine = 2;
const double _footerGap = 18;
const double _spinnerExtent = 14;
const double _spinnerStroke = 2;
const double _spinnerGap = 10;
const int _lineMaxLines = 2;
const BorderRadius _rowRadius = BorderRadius.all(
  Radius.circular(Shapes.radiusCell),
);

class FindResultsHeader extends StatelessWidget {
  const FindResultsHeader({
    super.key,
    required this.logCount,
    required this.dayCount,
    required this.sort,
    required this.onSort,
    required this.onClearAll,
    this.leading,
  });

  final int logCount;
  final int dayCount;
  final FindSort sort;
  final ValueChanged<FindSort> onSort;
  final VoidCallback onClearAll;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final FieldNotesTextStyles textStyles = context.textStyles;
    final Widget? shownLeading = leading;
    return Row(
      children: <Widget>[
        Expanded(
          child: Row(
            children: <Widget>[
              if (shownLeading != null) ...<Widget>[
                Flexible(flex: 3, child: shownLeading),
                const SizedBox(width: _leadingGap),
              ],
              Flexible(
                flex: 2,
                child: Text(
                  findCountLine(logCount, dayCount),
                  style: textStyles.hintAccent.copyWith(
                    color: context.colors.sage,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: _headerGap),
        _ClearAllButton(onPressed: onClearAll),
        const SizedBox(width: _headerGap),
        _SortControl(sort: sort, onSort: onSort),
      ],
    );
  }
}

class _ClearAllButton extends StatelessWidget {
  const _ClearAllButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      label: findClearAllLabel,
      onPressed: onPressed,
      borderRadius: _rowRadius,
      child: MinTarget(
        child: Center(
          widthFactor: 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _rowPadding),
            child: Text(
              findClearAllLabel,
              style: context.textStyles.buttonSans.copyWith(
                color: context.colors.accentInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SortControl extends StatelessWidget {
  const _SortControl({required this.sort, required this.onSort});

  final FindSort sort;
  final ValueChanged<FindSort> onSort;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    return AnchoredDropdown<FindSort>(
      current: sort,
      onSelected: onSort,
      choices: <AnchoredDropdownChoice<FindSort>>[
        for (final FindSort choice in FindSort.values)
          AnchoredDropdownChoice<FindSort>(
            value: choice,
            label: findSortChoiceLabel(choice),
          ),
      ],
      widensToFitChoices: true,
      builder: (BuildContext context, bool open, VoidCallback toggle) =>
          Pressable(
            label: 'Sort',
            value: findSortLabel(sort),
            onPressed: toggle,
            borderRadius: _rowRadius,
            child: MinTarget(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _rowPadding),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      findSortLabel(sort),
                      style: context.textStyles.labelSans.copyWith(
                        color: colors.mutedDeep,
                      ),
                    ),
                    const SizedBox(width: _rowPadding),
                    Icon(
                      open ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: colors.mutedDeep,
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class FindResultsList extends StatefulWidget {
  const FindResultsList({
    super.key,
    required this.results,
    required this.words,
    required this.today,
    required this.sort,
    required this.onSort,
    required this.onClearAll,
    required this.onOpenLog,
    this.leading,
    this.showsHeader = true,
    this.headerScrollsWithList = false,
    this.listTopGap = 0,
    this.padding = EdgeInsets.zero,
    this.maxListWidth = double.infinity,
  });

  final FindResults results;
  final String words;
  final DateTime today;
  final FindSort sort;
  final ValueChanged<FindSort> onSort;
  final VoidCallback onClearAll;
  final ValueChanged<String> onOpenLog;
  final Widget? leading;
  final bool showsHeader;
  final bool headerScrollsWithList;
  final double listTopGap;
  final EdgeInsets padding;
  final double maxListWidth;

  @override
  State<FindResultsList> createState() => _FindResultsListState();
}

class _FindResultsListState extends State<FindResultsList> {
  final ScrollController _scroll = ScrollController();
  int _shown = findResultsPageSize;
  bool _awaitingLayout = false;

  @override
  void didUpdateWidget(FindResultsList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sort != widget.sort || oldWidget.words != widget.words) {
      _shown = findResultsPageSize;
      if (_scroll.hasClients) {
        _scroll.jumpTo(0);
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool get _moreRemain => _shown < widget.results.logCount;

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth == 0 &&
        notification.metrics.extentAfter < _loadAheadExtent) {
      _showMore();
    }
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (notification.depth == 0) {
      _showMoreWhileShort();
    }
    return false;
  }

  void _showMoreWhileShort() {
    if (!mounted || !_scroll.hasClients) {
      return;
    }
    if (_scroll.position.extentAfter < _loadAheadExtent) {
      _showMore();
    }
  }

  void _showMore() {
    if (!_moreRemain || _awaitingLayout) {
      return;
    }
    _awaitingLayout = true;
    setState(() => _shown += findResultsPageSize);
    WidgetsBinding.instance.addPostFrameCallback((Duration _) {
      _awaitingLayout = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_moreRemain) {
      WidgetsBinding.instance.addPostFrameCallback(
        (Duration _) => _showMoreWhileShort(),
      );
    }
    final Widget header = FindResultsHeader(
      logCount: widget.results.logCount,
      dayCount: widget.results.dayCount,
      sort: widget.sort,
      onSort: widget.onSort,
      onClearAll: widget.onClearAll,
      leading: widget.leading,
    );
    final bool headerInList =
        widget.showsHeader && widget.headerScrollsWithList;
    final Widget list = NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: SingleChildScrollView(
          key: findResultsScrollKey,
          controller: _scroll,
          padding: EdgeInsets.fromLTRB(
            widget.padding.left,
            headerInList ? widget.padding.top : 0,
            widget.padding.right,
            widget.padding.bottom,
          ),
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxListWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  if (headerInList) header,
                  SizedBox(height: widget.listTopGap),
                  ..._groups(context),
                  const SizedBox(height: _footerGap),
                  if (_moreRemain)
                    _LoadingFooter(sort: widget.sort)
                  else
                    _EndFooter(logCount: widget.results.logCount),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!widget.showsHeader || headerInList) {
      return list;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: EdgeInsets.fromLTRB(
            widget.padding.left,
            widget.padding.top,
            widget.padding.right,
            0,
          ),
          child: header,
        ),
        Expanded(child: list),
      ],
    );
  }

  List<Widget> _groups(BuildContext context) {
    final List<String> foldedWords = <String>[
      for (final String word in findWordsOf(widget.words)) foldForFind(word),
    ];
    final List<Widget> children = <Widget>[];
    int remaining = _shown;
    for (final FindDayGroup group in widget.results.groups) {
      if (remaining <= 0) {
        break;
      }
      final List<FindLog> logs = group.logs.take(remaining).toList();
      remaining -= logs.length;
      children.add(
        _DayGroup(
          day: group.day,
          today: widget.today,
          logs: logs,
          foldedWords: foldedWords,
          onOpenLog: widget.onOpenLog,
          first: children.isEmpty,
        ),
      );
    }
    return children;
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.day,
    required this.today,
    required this.logs,
    required this.foldedWords,
    required this.onOpenLog,
    required this.first,
  });

  final Day day;
  final DateTime today;
  final List<FindLog> logs;
  final List<String> foldedWords;
  final ValueChanged<String> onOpenLog;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final Mood? mood = day.mood;
    return Padding(
      padding: EdgeInsets.only(top: first ? 0 : _groupGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: _flowerColumn,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: mood == null
                        ? const _EmptyMood()
                        : FlowerBloom.forMood(mood, size: _flowerExtent),
                  ),
                ),
                Expanded(
                  child: Text(
                    dayDetailHeadingFor(day.date, today: today).title,
                    style: context.textStyles.bannerSerif,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: _headingToRows),
          for (final FindLog log in logs)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: _flowerColumn - _rowPadding,
                bottom: _rowGap,
              ),
              child: _LogRow(
                log: log,
                foldedWords: foldedWords,
                onOpen: () => onOpenLog(log.entry.id),
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyMood extends StatelessWidget {
  const _EmptyMood();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        key: findEmptyMoodKey,
        dimension: _flowerExtent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.fromBorderSide(
              BorderSide(
                color: context.colors.placeholder,
                width: Shapes.outlineWidth,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String findRowStamp(BuildContext context, Entry entry) {
  final DateTime at = DateTime.fromMillisecondsSinceEpoch(entry.createdAt);
  final String clock = formatClock(context, TimeOfDay.fromDateTime(at));
  final String kind = logTypeLabelFor(entry.type);
  return switch (entry.type) {
    EntryType.text => '$clock · $kind',
    EntryType.voice || EntryType.video =>
      '$clock · $kind · ${formatMediaDuration(entry.durationMs)}',
  };
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.log,
    required this.foldedWords,
    required this.onOpen,
  });

  final FindLog log;
  final List<String> foldedWords;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final FieldNotesTextStyles textStyles = context.textStyles;
    final String stamp = findRowStamp(context, log.entry);
    final TextStyle lineStyle = textStyles.bodySans;
    return Pressable(
      key: findResultRowKey(log.entry.id),
      label: log.line.isEmpty ? stamp : '$stamp, ${log.line}',
      onPressed: onOpen,
      borderRadius: _rowRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => HoverFill(
        hovered: hovered,
        borderRadius: _rowRadius,
        position: DecorationPosition.background,
        child: Padding(
          padding: const EdgeInsets.all(_rowPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(stamp, style: textStyles.stampAccent),
              const SizedBox(height: _stampToLine),
              Text.rich(
                TextSpan(
                  style: lineStyle,
                  children: findHighlightedSpans(log.line, foldedWords),
                ),
                maxLines: _lineMaxLines,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<TextSpan> findHighlightedSpans(String line, List<String> foldedWords) {
  final List<int> foldedStarts = <int>[];
  final List<int> foldedEnds = <int>[];
  final StringBuffer folded = StringBuffer();
  final RuneIterator runes = line.runes.iterator;
  while (runes.moveNext()) {
    final String piece = foldForFind(runes.currentAsString);
    final int start = runes.rawIndex;
    final int end = start + runes.currentSize;
    for (int unit = 0; unit < piece.length; unit++) {
      foldedStarts.add(start);
      foldedEnds.add(end);
    }
    folded.write(piece);
  }
  final String foldedLine = folded.toString();
  final List<bool> marked = List<bool>.filled(line.length, false);
  for (final String word in foldedWords) {
    if (word.isEmpty) {
      continue;
    }
    int from = foldedLine.indexOf(word);
    while (from >= 0) {
      final int start = foldedStarts[from];
      final int end = foldedEnds[from + word.length - 1];
      for (int index = start; index < end; index++) {
        marked[index] = true;
      }
      from = foldedLine.indexOf(word, from + 1);
    }
  }
  final List<TextSpan> spans = <TextSpan>[];
  int runStart = 0;
  for (int index = 1; index <= line.length; index++) {
    if (index == line.length || marked[index] != marked[runStart]) {
      final String text = line.substring(runStart, index);
      spans.add(
        marked[runStart]
            ? TextSpan(
                text: text,
                style: const TextStyle(backgroundColor: Palette.highlight),
              )
            : TextSpan(text: text),
      );
      runStart = index;
    }
  }
  return spans;
}

class _LoadingFooter extends StatelessWidget {
  const _LoadingFooter({required this.sort});

  final FindSort sort;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const SizedBox.square(
          dimension: _spinnerExtent,
          child: CircularProgressIndicator(
            strokeWidth: _spinnerStroke,
            color: Palette.coral,
          ),
        ),
        const SizedBox(width: _spinnerGap),
        Text(findLoadingLine(sort), style: context.textStyles.hintAccent),
      ],
    );
  }
}

class _EndFooter extends StatelessWidget {
  const _EndFooter({required this.logCount});

  final int logCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        const DashedDivider(),
        const SizedBox(height: _footerGap),
        Text(findEndLine(logCount), style: context.textStyles.hintAccent),
      ],
    );
  }
}
