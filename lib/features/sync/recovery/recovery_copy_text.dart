import 'package:flutter/foundation.dart';

const int recoveryWordCount = 12;
const int recoveryColumnLength = recoveryWordCount ~/ 2;
const String recoveryCopyBrand = 'FIELD NOTES';
const String recoveryCopyTitle = 'Recovery phrase';
const String recoveryPasteHeading = 'To paste, all 12 in order:';
const String recoveryServerLabel = 'Server';
const String recoverySavedLabel = 'Saved';
const String recoveryKeepPrivateLine =
    'Keep this private. Anyone who has it can open your journal.';
const String recoveryHowToUseLine =
    'To use it: Settings, Sync & storage, Restore with recovery phrase.';
const String recoveryTextLineEnding = '\r\n';

const String _rule = '----------------------------------------';
const int _numberWidth = 4;
const int _numberToWordGap = 2;
const int _columnGap = 6;
const int _labelWidth = 8;

const List<String> _monthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

@immutable
final class RecoveryCopyContent {
  RecoveryCopyContent({
    required List<String> words,
    required this.server,
    required this.savedOn,
  }) : words = checkedRecoveryWords(words) {
    if (server.trim().isEmpty) {
      throw ArgumentError.value(server, 'server', 'must name the server');
    }
  }

  final List<String> words;
  final String server;
  final DateTime savedOn;

  List<String> get leftColumn => words.sublist(0, recoveryColumnLength);

  List<String> get rightColumn => words.sublist(recoveryColumnLength);

  String get savedDate => recoverySavedDate(savedOn);
}

List<String> checkedRecoveryWords(List<String> words) {
  if (words.length != recoveryWordCount) {
    throw ArgumentError.value(
      words.length,
      'words',
      'must hold exactly $recoveryWordCount recovery words',
    );
  }
  if (words.any((String word) => word.trim().isEmpty || word.contains(' '))) {
    throw ArgumentError.value(
      '${words.length} words',
      'words',
      'must each be one word with no spaces',
    );
  }
  return List<String>.unmodifiable(words);
}

String recoverySavedDate(DateTime day) =>
    '${day.day} ${_monthNames[day.month - 1]} ${day.year}';

String recoveryPasteText(List<String> words) => words.join(' ');

String recoveryCopyText(RecoveryCopyContent content) {
  final int leftWordWidth =
      content.leftColumn
          .map((String word) => word.length)
          .reduce((int a, int b) => a > b ? a : b) +
      _columnGap;
  final List<String> columnRows = <String>[
    for (int row = 0; row < recoveryColumnLength; row++)
      _columnRow(
        leftNumber: row + 1,
        leftWord: content.leftColumn[row],
        rightNumber: row + 1 + recoveryColumnLength,
        rightWord: content.rightColumn[row],
        leftWordWidth: leftWordWidth,
      ),
  ];
  final List<String> lines = <String>[
    recoveryCopyBrand,
    recoveryCopyTitle,
    '',
    _rule,
    '',
    ...columnRows,
    '',
    _rule,
    '',
    recoveryPasteHeading,
    recoveryPasteText(content.leftColumn),
    recoveryPasteText(content.rightColumn),
    '',
    '${recoveryServerLabel.padRight(_labelWidth)}${content.server}',
    '${recoverySavedLabel.padRight(_labelWidth)}${content.savedDate}',
    '',
    recoveryKeepPrivateLine,
    '',
    recoveryHowToUseLine,
  ];
  return lines.map((String line) => '$line$recoveryTextLineEnding').join();
}

String _columnRow({
  required int leftNumber,
  required String leftWord,
  required int rightNumber,
  required String rightWord,
  required int leftWordWidth,
}) {
  final String gap = ' ' * _numberToWordGap;
  return '${'$leftNumber'.padLeft(_numberWidth)}$gap'
      '${leftWord.padRight(leftWordWidth)}'
      '${'$rightNumber'.padLeft(_numberWidth)}$gap$rightWord';
}
