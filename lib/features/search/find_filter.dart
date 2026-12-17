import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/domain/notes/note_plain_text.dart';
import 'package:field_notes/features/entry_cards/compact/log_preview.dart';
import 'package:field_notes/features/note_engine/capabilities.dart';
import 'package:flutter/foundation.dart';

const String untitledVoiceLine = 'Voice recording';
const String untitledVideoLine = 'Video recording';

@immutable
sealed class FindPick {
  const FindPick();

  const factory FindPick.kind(EntryType kind) = FindKindPick;

  const factory FindPick.mood(Mood mood) = FindMoodPick;

  static const FindPick words = FindWordsPick();
}

final class FindKindPick extends FindPick {
  const FindKindPick(this.kind);

  final EntryType kind;

  @override
  bool operator ==(Object other) => other is FindKindPick && other.kind == kind;

  @override
  int get hashCode => Object.hash(FindKindPick, kind);

  @override
  String toString() => 'FindPick.kind(${kind.name})';
}

final class FindMoodPick extends FindPick {
  const FindMoodPick(this.mood);

  final Mood mood;

  @override
  bool operator ==(Object other) => other is FindMoodPick && other.mood == mood;

  @override
  int get hashCode => Object.hash(FindMoodPick, mood);

  @override
  String toString() => 'FindPick.mood(${mood.name})';
}

final class FindWordsPick extends FindPick {
  const FindWordsPick();

  @override
  bool operator ==(Object other) => other is FindWordsPick;

  @override
  int get hashCode => (FindWordsPick).hashCode;

  @override
  String toString() => 'FindPick.words';
}

@immutable
final class FindPicks {
  FindPicks({
    Set<EntryType> kinds = const <EntryType>{},
    Set<Mood> moods = const <Mood>{},
    this.words = '',
  }) : kinds = Set<EntryType>.unmodifiable(kinds),
       moods = Set<Mood>.unmodifiable(moods);

  static final FindPicks none = FindPicks();

  final Set<EntryType> kinds;
  final Set<Mood> moods;
  final String words;

  bool get hasWords => findWordsOf(words).isNotEmpty;

  bool get isEmpty => kinds.isEmpty && moods.isEmpty && !hasWords;

  int get count => kinds.length + moods.length + (hasWords ? 1 : 0);

  List<EntryType> get orderedKinds => <EntryType>[
    for (final EntryType kind in EntryType.values)
      if (kinds.contains(kind)) kind,
  ];

  List<Mood> get orderedMoods => <Mood>[
    for (final Mood mood in moodOrder)
      if (moods.contains(mood)) mood,
  ];

  FindPicks copyWith({Set<EntryType>? kinds, Set<Mood>? moods, String? words}) {
    return FindPicks(
      kinds: kinds ?? this.kinds,
      moods: moods ?? this.moods,
      words: words ?? this.words,
    );
  }

  FindPicks toggleKind(EntryType kind) => copyWith(
    kinds: kinds.contains(kind)
        ? <EntryType>{...kinds}.difference(<EntryType>{kind})
        : <EntryType>{...kinds, kind},
  );

  FindPicks toggleMood(Mood mood) => copyWith(
    moods: moods.contains(mood)
        ? <Mood>{...moods}.difference(<Mood>{mood})
        : <Mood>{...moods, mood},
  );

  FindPicks without(FindPick pick) {
    switch (pick) {
      case FindKindPick(:final EntryType kind):
        return copyWith(kinds: <EntryType>{...kinds}..remove(kind));
      case FindMoodPick(:final Mood mood):
        return copyWith(moods: <Mood>{...moods}..remove(mood));
      case FindWordsPick():
        return copyWith(words: '');
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindPicks &&
          setEquals(kinds, other.kinds) &&
          setEquals(moods, other.moods) &&
          words == other.words;

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(kinds),
    Object.hashAllUnordered(moods),
    words,
  );

  @override
  String toString() =>
      'FindPicks(kinds: $orderedKinds, moods: $orderedMoods, words: "$words")';
}

enum FindSort { newestFirst, oldestFirst }

@immutable
final class FindLog {
  const FindLog({required this.entry, required this.day, required this.line});

  final Entry entry;
  final Day day;
  final String line;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindLog &&
          other.entry == entry &&
          other.day == day &&
          other.line == line;

  @override
  int get hashCode => Object.hash(entry, day, line);
}

@immutable
final class FindDayGroup {
  FindDayGroup({required this.day, required List<FindLog> logs})
    : logs = List<FindLog>.unmodifiable(logs);

  final Day day;
  final List<FindLog> logs;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindDayGroup && other.day == day && listEquals(logs, other.logs);

  @override
  int get hashCode => Object.hash(day, Object.hashAll(logs));
}

@immutable
final class FindResults {
  FindResults({required List<FindDayGroup> groups})
    : groups = List<FindDayGroup>.unmodifiable(groups),
      logCount = groups.fold<int>(
        0,
        (int sum, FindDayGroup group) => sum + group.logs.length,
      ),
      dayCount = groups.length;

  static final FindResults empty = FindResults(groups: const <FindDayGroup>[]);

  final List<FindDayGroup> groups;
  final int logCount;
  final int dayCount;

  bool get isEmpty => logCount == 0;

  List<FindLog> get logs => <FindLog>[
    for (final FindDayGroup group in groups) ...group.logs,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindResults && listEquals(groups, other.groups);

  @override
  int get hashCode => Object.hashAll(groups);
}

@immutable
final class FindAvailability {
  FindAvailability({
    required Map<EntryType, bool> kinds,
    required Map<Mood, bool> moods,
  }) : _kinds = Map<EntryType, bool>.unmodifiable(kinds),
       _moods = Map<Mood, bool>.unmodifiable(moods);

  static final FindAvailability all = FindAvailability(
    kinds: <EntryType, bool>{
      for (final EntryType kind in EntryType.values) kind: true,
    },
    moods: <Mood, bool>{for (final Mood mood in Mood.values) mood: true},
  );

  final Map<EntryType, bool> _kinds;
  final Map<Mood, bool> _moods;

  bool isKindAvailable(EntryType kind) => _kinds[kind] ?? false;

  bool isMoodAvailable(Mood mood) => _moods[mood] ?? false;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindAvailability &&
          mapEquals(_kinds, other._kinds) &&
          mapEquals(_moods, other._moods);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(
      _kinds.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAllUnordered(
      _moods.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

const Map<String, String> _accentlessLatin = <String, String>{
  'à': 'a',
  'á': 'a',
  'â': 'a',
  'ã': 'a',
  'ä': 'a',
  'å': 'a',
  'ā': 'a',
  'ă': 'a',
  'ą': 'a',
  'ǎ': 'a',
  'ç': 'c',
  'ć': 'c',
  'ĉ': 'c',
  'ċ': 'c',
  'č': 'c',
  'ď': 'd',
  'đ': 'd',
  'è': 'e',
  'é': 'e',
  'ê': 'e',
  'ë': 'e',
  'ē': 'e',
  'ĕ': 'e',
  'ė': 'e',
  'ę': 'e',
  'ě': 'e',
  'ĝ': 'g',
  'ğ': 'g',
  'ġ': 'g',
  'ģ': 'g',
  'ĥ': 'h',
  'ħ': 'h',
  'ì': 'i',
  'í': 'i',
  'î': 'i',
  'ï': 'i',
  'ĩ': 'i',
  'ī': 'i',
  'ĭ': 'i',
  'į': 'i',
  'ı': 'i',
  'ǐ': 'i',
  'ĵ': 'j',
  'ķ': 'k',
  'ĺ': 'l',
  'ļ': 'l',
  'ľ': 'l',
  'ŀ': 'l',
  'ł': 'l',
  'ñ': 'n',
  'ń': 'n',
  'ņ': 'n',
  'ň': 'n',
  'ò': 'o',
  'ó': 'o',
  'ô': 'o',
  'õ': 'o',
  'ö': 'o',
  'ø': 'o',
  'ō': 'o',
  'ŏ': 'o',
  'ő': 'o',
  'ǒ': 'o',
  'ŕ': 'r',
  'ŗ': 'r',
  'ř': 'r',
  'ś': 's',
  'ŝ': 's',
  'ş': 's',
  'š': 's',
  'ș': 's',
  'ţ': 't',
  'ť': 't',
  'ŧ': 't',
  'ț': 't',
  'ù': 'u',
  'ú': 'u',
  'û': 'u',
  'ü': 'u',
  'ũ': 'u',
  'ū': 'u',
  'ŭ': 'u',
  'ů': 'u',
  'ű': 'u',
  'ų': 'u',
  'ǔ': 'u',
  'ŵ': 'w',
  'ý': 'y',
  'ÿ': 'y',
  'ŷ': 'y',
  'ź': 'z',
  'ż': 'z',
  'ž': 'z',
};

const int _firstCombiningMark = 0x0300;
const int _lastCombiningMark = 0x036F;

String foldForFind(String text) {
  final StringBuffer folded = StringBuffer();
  for (final int rune in text.toLowerCase().runes) {
    if (rune >= _firstCombiningMark && rune <= _lastCombiningMark) {
      continue;
    }
    final String char = String.fromCharCode(rune);
    folded.write(_accentlessLatin[char] ?? char);
  }
  return folded.toString();
}

final RegExp _whitespace = RegExp(r'\s+');
final RegExp _doubleQuoteMarks = RegExp('["\u201C\u201D\u201E\u201F]');

List<String> findWordsOf(String words) => <String>[
  for (final String word
      in words.replaceAll(_doubleQuoteMarks, '').split(_whitespace))
    if (word.isNotEmpty) word,
];

List<String> _foldedWordsOf(String words) => <String>[
  for (final String word in findWordsOf(words)) foldForFind(word),
];

String _notePlainText(Entry entry) =>
    plainTextOf(entry.textContent ?? '', tables: tablesEnabled);

String _searchableTextOf(Entry entry, String? notePlainText) {
  final String title = logOwnTitle(entry) ?? '';
  switch (entry.type) {
    case EntryType.text:
      return '$title\n${notePlainText ?? _notePlainText(entry)}';
    case EntryType.voice:
    case EntryType.video:
      return title;
  }
}

List<String> _nonBlankLines(String text) => <String>[
  for (final String line in text.split('\n'))
    if (line.trim().isNotEmpty) line.trim(),
];

String resultLine(Entry entry, String words) {
  final String? title = logOwnTitle(entry);
  switch (entry.type) {
    case EntryType.voice:
      return title ?? untitledVoiceLine;
    case EntryType.video:
      return title ?? untitledVideoLine;
    case EntryType.text:
      final List<String> lines = _nonBlankLines(_notePlainText(entry));
      final List<String> folded = _foldedWordsOf(words);
      if (folded.isNotEmpty) {
        for (final String line in lines) {
          final String foldedLine = foldForFind(line);
          if (folded.any(foldedLine.contains)) {
            return line;
          }
        }
      }
      return title ?? (lines.isEmpty ? '' : lines.first);
  }
}

final class _Candidate {
  const _Candidate({
    required this.entry,
    required this.day,
    required this.foldedText,
  });

  final Entry entry;
  final Day day;
  final String foldedText;
}

List<_Candidate> _candidatesOf(
  List<Day> days,
  List<Entry> entries, {
  required bool needsText,
}) {
  final Map<String, Day> dayById = <String, Day>{
    for (final Day day in days) day.id: day,
  };
  return <_Candidate>[
    for (final Entry entry in entries)
      if (dayById[entry.dayId] case final Day day)
        _Candidate(
          entry: entry,
          day: day,
          foldedText: needsText
              ? foldForFind(_searchableTextOf(entry, null))
              : '',
        ),
  ];
}

bool _matches(
  _Candidate candidate,
  Set<EntryType> kinds,
  Set<Mood> moods,
  List<String> foldedWords,
) {
  if (kinds.isNotEmpty && !kinds.contains(candidate.entry.type)) {
    return false;
  }
  if (moods.isNotEmpty) {
    final Mood? mood = candidate.day.mood;
    if (mood == null || !moods.contains(mood)) {
      return false;
    }
  }
  return foldedWords.every(candidate.foldedText.contains);
}

int _byDate(Day a, Day b) {
  final int byDate = a.date.compareTo(b.date);
  return byDate != 0 ? byDate : a.id.compareTo(b.id);
}

int _byCreated(Entry a, Entry b) {
  final int byCreated = a.createdAt.compareTo(b.createdAt);
  return byCreated != 0 ? byCreated : a.id.compareTo(b.id);
}

FindResults findResults(
  List<Day> days,
  List<Entry> entries,
  FindPicks picks,
  FindSort sort,
) {
  final List<String> foldedWords = _foldedWordsOf(picks.words);
  final List<_Candidate> candidates = _candidatesOf(
    days,
    entries,
    needsText: foldedWords.isNotEmpty,
  );
  final Map<String, Day> matchedDays = <String, Day>{};
  final Map<String, List<Entry>> matchedByDay = <String, List<Entry>>{};
  for (final _Candidate candidate in candidates) {
    if (_matches(candidate, picks.kinds, picks.moods, foldedWords)) {
      matchedDays[candidate.day.id] = candidate.day;
      (matchedByDay[candidate.day.id] ??= <Entry>[]).add(candidate.entry);
    }
  }
  final int direction = switch (sort) {
    FindSort.newestFirst => -1,
    FindSort.oldestFirst => 1,
  };
  final List<Day> orderedDays = matchedDays.values.toList()
    ..sort((Day a, Day b) => direction * _byDate(a, b));
  return FindResults(
    groups: <FindDayGroup>[
      for (final Day day in orderedDays)
        FindDayGroup(
          day: day,
          logs: <FindLog>[
            for (final Entry entry in (List<Entry>.of(
              matchedByDay[day.id]!,
            )..sort((Entry a, Entry b) => direction * _byCreated(a, b))))
              FindLog(
                entry: entry,
                day: day,
                line: resultLine(entry, picks.words),
              ),
          ],
        ),
    ],
  );
}

FindAvailability pickAvailability(
  List<Day> days,
  List<Entry> entries,
  FindPicks picks,
) {
  final List<String> foldedWords = _foldedWordsOf(picks.words);
  final List<_Candidate> candidates = _candidatesOf(
    days,
    entries,
    needsText: foldedWords.isNotEmpty,
  );
  bool findsAny(Set<EntryType> kinds, Set<Mood> moods) => candidates.any(
    (_Candidate candidate) => _matches(candidate, kinds, moods, foldedWords),
  );
  return FindAvailability(
    kinds: <EntryType, bool>{
      for (final EntryType kind in EntryType.values)
        kind:
            picks.kinds.contains(kind) ||
            findsAny(<EntryType>{kind}, picks.moods),
    },
    moods: <Mood, bool>{
      for (final Mood mood in Mood.values)
        mood: picks.moods.contains(mood) || findsAny(picks.kinds, <Mood>{mood}),
    },
  );
}
