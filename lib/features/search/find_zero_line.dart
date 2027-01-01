import 'package:field_notes/design/interaction/hover_fill.dart';
import 'package:field_notes/design/interaction/min_target.dart';
import 'package:field_notes/design/interaction/pressable.dart';
import 'package:field_notes/design/tokens/tokens.dart';
import 'package:field_notes/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

import 'find_filter.dart';
import 'find_pick_chip.dart';
import 'find_picks_summary.dart';

const String findNothingMatchesLine = 'nothing matches, try removing one';

ValueKey<String> findRemovePickKey(FindPick pick) =>
    ValueKey<String>('find-remove-$pick');

const double _chipHeight = 34;
const double _drawingSize = 20;
const double _drawingGap = 6;
const double _closeGap = 8;
const double _closeSize = 16;
const double _chipLeading = 12;
const double _chipTrailing = 10;
const double _chipSpacing = 10;
const double _kickerGap = 8;
const BorderRadius _chipRadius = BorderRadius.all(
  Radius.circular(_chipHeight / 2),
);

class FindZeroLine extends StatelessWidget {
  const FindZeroLine({super.key, required this.picks, required this.onRemove});

  final FindPicks picks;
  final ValueChanged<FindPick> onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            findNothingMatchesLine,
            style: context.textStyles.sectionHeaderAccent,
          ),
          const SizedBox(height: _kickerGap),
          Wrap(
            spacing: _chipSpacing,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final EntryType kind in picks.orderedKinds)
                _RemovableChip(
                  pick: FindPick.kind(kind),
                  label: findKindLabel(kind),
                  drawing: FindPickDrawing.kind(kind, size: _drawingSize),
                  onRemove: onRemove,
                ),
              for (final Mood mood in picks.orderedMoods)
                _RemovableChip(
                  pick: FindPick.mood(mood),
                  label: mood.label,
                  drawing: FindPickDrawing.mood(mood, size: _drawingSize),
                  onRemove: onRemove,
                ),
              if (picks.hasWords)
                _RemovableChip(
                  pick: FindPick.words,
                  label: findQuotedWords(picks.words),
                  onRemove: onRemove,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RemovableChip extends StatelessWidget {
  const _RemovableChip({
    required this.pick,
    required this.label,
    required this.onRemove,
    this.drawing,
  });

  final FindPick pick;
  final String label;
  final ValueChanged<FindPick> onRemove;
  final Widget? drawing;

  @override
  Widget build(BuildContext context) {
    final FieldNotesColors colors = context.colors;
    final Widget? shownDrawing = drawing;
    return Pressable(
      key: findRemovePickKey(pick),
      label: 'Remove $label',
      onPressed: () => onRemove(pick),
      borderRadius: _chipRadius,
      paintsHover: false,
      builder: (BuildContext context, bool hovered) => MinTarget(
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: const BoxDecoration(
              borderRadius: _chipRadius,
              border: Border.fromBorderSide(
                BorderSide(color: Palette.coral, width: Shapes.outlineWidth),
              ),
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Palette.coral12,
                borderRadius: _chipRadius,
              ),
              child: HoverFill(
                hovered: hovered,
                borderRadius: _chipRadius,
                position: DecorationPosition.background,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: _chipHeight),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: _chipLeading,
                      end: _chipTrailing,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (shownDrawing != null) ...<Widget>[
                          shownDrawing,
                          const SizedBox(width: _drawingGap),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            style: context.textStyles.labelSans.copyWith(
                              color: colors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: _closeGap),
                        Icon(Icons.close, size: _closeSize, color: colors.ink),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
