import 'package:field_notes/design/tokens/tokens.dart';
import 'package:flutter/widgets.dart';

const double numberedWordColumnGap = 28;
const double numberedWordRowGap = 8;
const double _numberWidth = 20;
const double _numberGap = 8;
const double _wordSize = 18;

int rowsForColumns(int count, int columns) => (count + columns - 1) ~/ columns;

class NumberedColumns extends StatelessWidget {
  const NumberedColumns({
    super.key,
    required this.columns,
    required this.children,
    this.columnGap = numberedWordColumnGap,
    this.rowGap = numberedWordRowGap,
  }) : assert(columns > 0);

  final int columns;
  final List<Widget> children;
  final double columnGap;
  final double rowGap;

  @override
  Widget build(BuildContext context) {
    final int rows = rowsForColumns(children.length, columns);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (int column = 0; column < columns; column++) ...<Widget>[
          if (column > 0) SizedBox(width: columnGap),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (
                  int index = column * rows;
                  index < children.length && index < (column + 1) * rows;
                  index++
                ) ...<Widget>[
                  if (index > column * rows) SizedBox(height: rowGap),
                  children[index],
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class NumberedWordTile extends StatelessWidget {
  const NumberedWordTile({
    super.key,
    required this.position,
    required this.word,
  });

  final int position;
  final String word;

  @override
  Widget build(BuildContext context) {
    final FieldNotesTextStyles textStyles = context.textStyles;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          SizedBox(
            width: _numberWidth,
            child: Text('$position', style: textStyles.captionSans),
          ),
          const SizedBox(width: _numberGap),
          Flexible(
            child: Text(
              word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textStyles.sectionSerif.copyWith(fontSize: _wordSize),
            ),
          ),
        ],
      ),
    );
  }
}
