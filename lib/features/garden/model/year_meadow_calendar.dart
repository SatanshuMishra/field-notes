import 'package:field_notes/domain/settings/meadow_years.dart';
import 'package:flutter/foundation.dart';

export 'package:field_notes/domain/settings/meadow_years.dart';

const int _lockHour = 23;
const int _lastWeekFirstDay = 25;
const int _replayEndDay = 8;

enum NextYearButton { hidden, open, kept, locked }

@immutable
class YearMeadowMoment {
  const YearMeadowMoment({
    required this.currentYear,
    required this.nextYearButton,
    required this.pickerLine,
    required this.listsNextYear,
    required this.replayYear,
    required this.needsPick,
  });

  final int currentYear;
  final NextYearButton nextYearButton;
  final String? pickerLine;
  final bool listsNextYear;
  final int? replayYear;
  final bool needsPick;

  int get nextYear => currentYear + 1;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is YearMeadowMoment &&
          currentYear == other.currentYear &&
          nextYearButton == other.nextYearButton &&
          pickerLine == other.pickerLine &&
          listsNextYear == other.listsNextYear &&
          replayYear == other.replayYear &&
          needsPick == other.needsPick;

  @override
  int get hashCode => Object.hash(
    currentYear,
    nextYearButton,
    pickerLine,
    listsNextYear,
    replayYear,
    needsPick,
  );

  @override
  String toString() =>
      'YearMeadowMoment(currentYear: $currentYear, '
      'nextYearButton: $nextYearButton, pickerLine: $pickerLine, '
      'listsNextYear: $listsNextYear, replayYear: $replayYear, '
      'needsPick: $needsPick)';
}

YearMeadowMoment yearMeadowAt(
  DateTime local, {
  required Map<int, int> picks,
  required Set<int> replayed,
}) {
  final int currentYear = local.year;
  final int nextYear = currentYear + 1;
  final NextYearButton button = _nextYearButtonAt(
    local,
    nextYearPicked: picks.containsKey(nextYear),
  );
  return YearMeadowMoment(
    currentYear: currentYear,
    nextYearButton: button,
    pickerLine: _pickerLineFor(button, nextYear),
    listsNextYear: button != NextYearButton.hidden,
    replayYear: _replayYearAt(local, picks: picks, replayed: replayed),
    needsPick:
        currentYear >= firstPickedMeadowYear && !picks.containsKey(currentYear),
  );
}

NextYearButton _nextYearButtonAt(
  DateTime local, {
  required bool nextYearPicked,
}) {
  final DateTime lastWeek = DateTime(local.year, 12, _lastWeekFirstDay);
  final DateTime lock = DateTime(local.year, 12, 31, _lockHour);
  if (local.isBefore(lastWeek)) {
    return NextYearButton.hidden;
  }
  if (local.isBefore(lock)) {
    return nextYearPicked ? NextYearButton.kept : NextYearButton.open;
  }
  return nextYearPicked ? NextYearButton.locked : NextYearButton.hidden;
}

String? _pickerLineFor(NextYearButton button, int nextYear) => switch (button) {
  NextYearButton.hidden => null,
  NextYearButton.open => "Pick where $nextYear's flowers grow.",
  NextYearButton.kept => 'Change it any time until December 31.',
  NextYearButton.locked => 'It opens at midnight.',
};

int? _replayYearAt(
  DateTime local, {
  required Map<int, int> picks,
  required Set<int> replayed,
}) {
  final int lastYear = local.year - 1;
  final bool inFirstWeek = local.isBefore(
    DateTime(local.year, 1, _replayEndDay),
  );
  if (!inFirstWeek ||
      !picks.containsKey(local.year) ||
      replayed.contains(lastYear)) {
    return null;
  }
  return lastYear;
}
