import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:flutter_test/flutter_test.dart';

Day _day(String date, {Mood? mood}) =>
    Day(id: 'day-$date', date: date, mood: mood, createdAt: 0, updatedAt: 0);

Entry _log(
  String id,
  Day day, {
  EntryType type = EntryType.text,
  String? text,
  String? title,
  int hour = 9,
  int minute = 0,
}) {
  final List<int> parts = day.date.split('-').map(int.parse).toList();
  final int at = DateTime(
    parts[0],
    parts[1],
    parts[2],
    hour,
    minute,
  ).millisecondsSinceEpoch;
  return Entry(
    id: id,
    dayId: day.id,
    type: type,
    textContent: text,
    title: title,
    createdAt: at,
    updatedAt: at,
  );
}

List<String> _ids(FindResults results) => <String>[
  for (final FindLog log in results.logs) log.entry.id,
];

List<String> _found(
  List<Day> days,
  List<Entry> entries, {
  Set<EntryType> kinds = const <EntryType>{},
  Set<Mood> moods = const <Mood>{},
  String words = '',
}) => _ids(
  findResults(
    days,
    entries,
    FindPicks(kinds: kinds, moods: moods, words: words),
    FindSort.newestFirst,
  ),
);

void main() {
  group('findResults picks', () {
    test('kinds match any picked kind', () {
      final Day a = _day('2026-12-01');
      final Day b = _day('2026-12-02');
      final Day c = _day('2026-12-03');
      final List<Entry> entries = <Entry>[
        _log('n1', a, text: 'one'),
        _log('v1', a, type: EntryType.voice, hour: 10),
        _log('n2', b, text: 'two'),
        _log('x1', b, type: EntryType.video, hour: 11),
        _log('v2', c, type: EntryType.voice),
      ];

      final List<String> found = _found(
        <Day>[a, b, c],
        entries,
        kinds: <EntryType>{EntryType.voice, EntryType.video},
      );

      expect(found, unorderedEquals(<String>['v1', 'x1', 'v2']));
      expect(found.toSet(), hasLength(found.length));
    });

    test('moods match any picked mood and skip days without one', () {
      final Day calm = _day('2026-12-01', mood: Mood.calm);
      final Day happy = _day('2026-12-02', mood: Mood.happy);
      final Day none = _day('2026-12-03');
      final List<Entry> entries = <Entry>[
        _log('calm', calm, text: 'a'),
        _log('happy', happy, text: 'b'),
        _log('none', none, text: 'c'),
      ];

      expect(
        _found(
          <Day>[calm, happy, none],
          entries,
          moods: <Mood>{Mood.calm, Mood.happy},
        ),
        unorderedEquals(<String>['calm', 'happy']),
      );
    });

    test('groups and words narrow together', () {
      final Day calm = _day('2026-12-12', mood: Mood.calm);
      final Day tired = _day('2026-12-10', mood: Mood.tired);
      final List<Entry> entries = <Entry>[
        _log('lake-note', calm, text: 'Walked down to the lake'),
        _log('calm-note', calm, text: 'Soup and rain', hour: 10),
        _log('calm-voice', calm, type: EntryType.voice, title: 'Lake walk'),
        _log('tired-note', tired, text: 'The lake at night'),
        _log('tired-voice', tired, type: EntryType.voice, title: 'Lake'),
      ];

      expect(
        _found(
          <Day>[calm, tired],
          entries,
          kinds: <EntryType>{EntryType.text},
          moods: <Mood>{Mood.calm},
          words: 'lake',
        ),
        <String>['lake-note'],
      );
    });

    test('an empty filter matches every log', () {
      final Day a = _day('2026-12-01', mood: Mood.sad);
      final Day b = _day('2026-12-02');
      final Day c = _day('2026-12-03', mood: Mood.calm);
      final List<Entry> entries = <Entry>[
        _log('1', a, text: 'one'),
        _log('2', a, type: EntryType.voice, hour: 10),
        _log('3', b, type: EntryType.video),
        _log('4', c, text: 'four'),
        _log('5', c, type: EntryType.voice, hour: 11),
      ];

      expect(FindPicks.none.isEmpty, isTrue);
      expect(
        _found(<Day>[a, b, c], entries),
        unorderedEquals(<String>['1', '2', '3', '4', '5']),
      );
    });
  });

  group('findResults words', () {
    test('every word must appear in the log', () {
      final Day day = _day('2026-12-01');
      final List<Entry> entries = <Entry>[
        _log('walked', day, text: 'Walked to the lake'),
        _log('only', day, text: 'Lake only', hour: 10),
      ];

      expect(_found(<Day>[day], entries, words: 'lake walk'), <String>[
        'walked',
      ]);
    });

    test('case and accents do not matter', () {
      final Day day = _day('2026-12-01');
      final List<Entry> entries = <Entry>[
        _log('lait', day, text: 'Café au lait'),
        _log('station', day, text: 'cafe by the station', hour: 10),
      ];

      expect(
        _found(<Day>[day], entries, words: 'CAFE'),
        unorderedEquals(<String>['lait', 'station']),
      );
      expect(
        _found(<Day>[day], entries, words: 'café'),
        unorderedEquals(<String>['lait', 'station']),
      );
      expect(foldForFind('Ä'), 'a');
    });

    test('words match in any order and quote marks are ignored', () {
      final Day day = _day('2026-12-01');
      final List<Entry> entries = <Entry>[
        _log('voice', day, type: EntryType.voice, title: 'Lake walk'),
        _log('note', day, text: 'walk by the lake', hour: 10),
      ];

      expect(
        _found(<Day>[day], entries, words: 'lake walk'),
        unorderedEquals(<String>['voice', 'note']),
      );
      expect(
        _found(<Day>[day], entries, words: '"lake walk"'),
        unorderedEquals(<String>['voice', 'note']),
      );
    });

    test('notes match title and text and recordings match their title', () {
      final Day day = _day('2026-12-01');
      final List<Entry> entries = <Entry>[
        _log('list', day, title: 'Sunday list', text: 'milk'),
        _log(
          'morning',
          day,
          type: EntryType.voice,
          title: 'Morning walk',
          hour: 10,
        ),
        _log('untitled', day, type: EntryType.voice, hour: 11),
      ];

      expect(_found(<Day>[day], entries, words: 'sunday'), <String>['list']);
      expect(_found(<Day>[day], entries, words: 'morning'), <String>[
        'morning',
      ]);
      expect(_found(<Day>[day], entries, words: 'voice'), isEmpty);
    });

    test('dates and mood names are not words', () {
      final Day day = _day('2026-12-12', mood: Mood.calm);
      final List<Entry> entries = <Entry>[
        _log('quiet', day, text: 'quiet evening'),
      ];

      expect(_found(<Day>[day], entries, words: 'calm'), isEmpty);
      expect(_found(<Day>[day], entries, words: '2026'), isEmpty);
    });
  });

  group('findResults order and counts', () {
    final Day early = _day('2026-12-05');
    final Day late = _day('2026-12-16');
    final List<Entry> entries = <Entry>[
      _log('early-1330', early, text: 'a', hour: 13, minute: 30),
      _log('late-2100', late, text: 'b', hour: 21),
      _log('early-2100', early, text: 'c', hour: 21),
      _log('late-1330', late, text: 'd', hour: 13, minute: 30),
    ];

    List<String> datesOf(FindResults results) => <String>[
      for (final FindDayGroup group in results.groups) group.day.date,
    ];

    test('newest first puts the latest day and log first', () {
      final FindResults results = findResults(
        <Day>[early, late],
        entries,
        FindPicks.none,
        FindSort.newestFirst,
      );

      expect(datesOf(results), <String>['2026-12-16', '2026-12-05']);
      expect(_ids(results), <String>[
        'late-2100',
        'late-1330',
        'early-2100',
        'early-1330',
      ]);
    });

    test('oldest first reverses days and logs', () {
      final FindResults results = findResults(
        <Day>[early, late],
        entries,
        FindPicks.none,
        FindSort.oldestFirst,
      );

      expect(datesOf(results), <String>['2026-12-05', '2026-12-16']);
      expect(_ids(results), <String>[
        'early-1330',
        'early-2100',
        'late-1330',
        'late-2100',
      ]);
    });

    test('the result counts logs and days', () {
      final Day a = _day('2026-12-01');
      final Day b = _day('2026-12-02');
      final Day c = _day('2026-12-03');
      final Day d = _day('2026-12-04');
      final List<Entry> logs = <Entry>[
        _log('1', a, type: EntryType.voice),
        _log('2', a, type: EntryType.voice, hour: 10),
        _log('3', b, type: EntryType.voice),
        _log('4', c, type: EntryType.voice),
        _log('5', c, type: EntryType.voice, hour: 10),
        _log('6', d, type: EntryType.voice),
        _log('7', d, text: 'not a voice log', hour: 11),
      ];

      final FindResults results = findResults(
        <Day>[a, b, c, d],
        logs,
        FindPicks(kinds: <EntryType>{EntryType.voice}),
        FindSort.newestFirst,
      );

      expect(results.logCount, 6);
      expect(results.dayCount, 4);
    });
  });

  group('pickAvailability', () {
    test('an unpicked chip fades when alone in its group it finds nothing', () {
      final Day day = _day('2026-12-12', mood: Mood.calm);
      final List<Entry> entries = <Entry>[
        _log('note', day, text: 'Down by the lake'),
        _log('voice', day, type: EntryType.voice, title: 'Lake walk'),
        _log('video', day, type: EntryType.video, title: 'Snow', hour: 10),
      ];

      final FindAvailability availability = pickAvailability(
        <Day>[day],
        entries,
        FindPicks(kinds: <EntryType>{EntryType.voice}, words: 'lake'),
      );

      expect(availability.isKindAvailable(EntryType.video), isFalse);
      expect(availability.isKindAvailable(EntryType.text), isTrue);
      expect(availability.isKindAvailable(EntryType.voice), isTrue);
    });

    test('a picked chip never fades', () {
      final Day calm = _day('2026-12-12', mood: Mood.calm);
      final Day warm = _day('2026-12-14', mood: Mood.warm);
      final List<Entry> entries = <Entry>[
        _log('calm', calm, text: 'Walked to the lake'),
        _log('warm', warm, text: 'First proper snow'),
      ];

      final FindAvailability availability = pickAvailability(
        <Day>[calm, warm],
        entries,
        FindPicks(moods: <Mood>{Mood.calm}, words: 'snow'),
      );

      expect(availability.isMoodAvailable(Mood.calm), isTrue);
      expect(availability.isMoodAvailable(Mood.warm), isTrue);
    });

    test('mood chips fade against the picked kinds', () {
      final Day angry = _day('2026-11-09', mood: Mood.angry);
      final Day calm = _day('2026-12-12', mood: Mood.calm);
      final Day happy = _day('2026-12-16', mood: Mood.happy);
      final List<Entry> entries = <Entry>[
        _log('angry-note', angry, text: 'Missed the bus'),
        _log('calm-voice', calm, type: EntryType.voice, title: 'Lake walk'),
        _log('happy-voice', happy, type: EntryType.voice),
      ];

      final FindAvailability availability = pickAvailability(
        <Day>[angry, calm, happy],
        entries,
        FindPicks(kinds: <EntryType>{EntryType.voice}),
      );

      expect(availability.isMoodAvailable(Mood.angry), isFalse);
      expect(availability.isMoodAvailable(Mood.calm), isTrue);
      expect(availability.isMoodAvailable(Mood.happy), isTrue);
    });
  });

  group('resultLine', () {
    final Day day = _day('2026-12-12');

    test('a note shows the first line holding a typed word', () {
      final Entry note = _log('n', day, text: 'Morning\n\nWalked to the lake');

      expect(resultLine(note, 'lake'), 'Walked to the lake');
    });

    test('a note without words shows its title or first line', () {
      final Entry titled = _log('t', day, title: 'Sunday list', text: 'milk');
      final Entry untitled = _log(
        'u',
        day,
        text: 'Finished the book tonight.\n\nSat with the last page.',
      );

      expect(resultLine(titled, ''), 'Sunday list');
      expect(resultLine(untitled, ''), 'Finished the book tonight.');
    });

    test('recordings show their title or what they are', () {
      final Entry titled = _log(
        'v',
        day,
        type: EntryType.voice,
        title: 'Lake walk',
      );
      final Entry voice = _log('u', day, type: EntryType.voice);
      final Entry video = _log('x', day, type: EntryType.video);

      expect(resultLine(titled, ''), 'Lake walk');
      expect(resultLine(voice, ''), 'Voice recording');
      expect(resultLine(video, ''), 'Video recording');
    });
  });
}
