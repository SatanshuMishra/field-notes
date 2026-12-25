import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

import 'find_filter.dart';
import 'find_pick_chip.dart';

const String findChangeFiltersLabel = 'Change the filters';
const String findEditLabel = 'edit';

const double _iconSize = 20;
const double _drawingSize = 20;
const double _drawingGap = 6;
const double _itemGap = 16;
const double _iconGap = 14;

String findShownWords(String words) => findWordsOf(words).join(' ');

String findQuotedWords(String words) => '“${findShownWords(words)}”';

List<String> findPickNames(FindPicks picks) => <String>[
  if (picks.hasWords) findShownWords(picks.words),
  for (final EntryType kind in picks.orderedKinds) findKindLabel(kind),
  for (final Mood mood in picks.orderedMoods) mood.label,
];

enum FindSummaryWidth { fillsRow, hugsPicks }

class FindPicksSummary extends StatelessWidget {
  const FindPicksSummary({
    super.key,
    required this.picks,
    required this.crowdLimit,
    required this.onChange,
    this.padding = EdgeInsets.zero,
    this.borderRadius = BorderRadius.zero,
    this.hint,
    this.focusNode,
    this.width = FindSummaryWidth.fillsRow,
  });

  final FindPicks picks;
  final int crowdLimit;
  final VoidCallback onChange;
  final EdgeInsets padding;
  final BorderRadius borderRadius;
  final String? hint;
  final FocusNode? focusNode;
  final FindSummaryWidth width;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final FieldNotesTextStyles textStyles = context.textStyles;
    final bool crowded = picks.count > crowdLimit;
    final bool hugs = width == FindSummaryWidth.hugsPicks;
    final TextStyle itemStyle = textStyles.labelSans;
    return Pressable(
      label: '$findChangeFiltersLabel: ${findPickNames(picks).join(', ')}',
      hint: hint,
      onPressed: onChange,
      focusNode: focusNode,
      borderRadius: borderRadius,
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: hugs ? MainAxisSize.min : MainAxisSize.max,
          children: <Widget>[
            Icon(Icons.tune, size: _iconSize, color: colors.mutedDeep),
            const SizedBox(width: _iconGap),
            Flexible(
              fit: hugs ? FlexFit.loose : FlexFit.tight,
              child: ClipRect(
                child: UnconstrainedBox(
                  alignment: AlignmentDirectional.centerStart,
                  constrainedAxis: Axis.vertical,
                  clipBehavior: Clip.hardEdge,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: _itemGap,
                    children: <Widget>[
                      if (picks.hasWords)
                        _SummaryItem(
                          label: findQuotedWords(picks.words),
                          style: itemStyle,
                        ),
                      for (final EntryType kind in picks.orderedKinds)
                        _SummaryItem(
                          drawing: FindPickDrawing.kind(
                            kind,
                            size: _drawingSize,
                          ),
                          label: crowded ? null : findKindLabel(kind),
                          style: itemStyle,
                        ),
                      for (final Mood mood in picks.orderedMoods)
                        _SummaryItem(
                          drawing: FindPickDrawing.mood(
                            mood,
                            size: _drawingSize,
                          ),
                          label: crowded ? null : mood.label,
                          style: itemStyle,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: _itemGap),
            Text(
              findEditLabel,
              style: textStyles.buttonSans.copyWith(color: colors.accentInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({required this.style, this.drawing, this.label});

  final TextStyle style;
  final Widget? drawing;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final Widget? shownDrawing = drawing;
    final String? shownLabel = label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ?shownDrawing,
        if (shownDrawing != null && shownLabel != null)
          const SizedBox(width: _drawingGap),
        if (shownLabel != null) Text(shownLabel, maxLines: 1, style: style),
      ],
    );
  }
}
