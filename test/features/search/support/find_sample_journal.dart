import 'package:field_notes/domain/models/models.dart';

typedef FindSampleJournal = ({List<Day> days, List<Entry> entries});

final class _SampleLog {
  const _SampleLog.note(this.id, this.hour, this.minute, this.text)
    : type = EntryType.text,
      lengthSeconds = null;

  const _SampleLog.voice(
    this.id,
    this.hour,
    this.minute,
    this.text,
    this.lengthSeconds,
  ) : type = EntryType.voice;

  const _SampleLog.video(
    this.id,
    this.hour,
    this.minute,
    this.text,
    this.lengthSeconds,
  ) : type = EntryType.video;

  final String id;
  final EntryType type;
  final int hour;
  final int minute;
  final String text;
  final int? lengthSeconds;
}

final class _SampleDay {
  const _SampleDay(this.date, this.mood, this.logs);

  final String date;
  final Mood? mood;
  final List<_SampleLog> logs;
}

const List<_SampleDay> _sampleDays = <_SampleDay>[
  _SampleDay('2026-12-16', Mood.happy, <_SampleLog>[
    _SampleLog.note(
      'l1',
      21,
      12,
      'Finished the book tonight. Sat with the last page for a while before turning off the lamp.',
    ),
  ]),
  _SampleDay('2026-12-15', Mood.calm, <_SampleLog>[
    _SampleLog.voice('l2', 7, 30, 'Morning walk', 84),
    _SampleLog.note(
      'l3',
      22,
      2,
      'A slow day. Soup, rain on the window, an early night.',
    ),
  ]),
  _SampleDay('2026-12-14', Mood.warm, <_SampleLog>[
    _SampleLog.video('l4', 16, 10, 'Snow on the fence', 18),
    _SampleLog.note(
      'l5',
      20,
      45,
      'First proper snow. The kids next door built a lopsided snowman by the gate.',
    ),
  ]),
  _SampleDay('2026-12-12', Mood.calm, <_SampleLog>[
    _SampleLog.note(
      'l6',
      19,
      40,
      'Walked down to the lake after dinner. The water was so still it held the whole sky.',
    ),
    _SampleLog.voice('l7', 20, 5, 'Lake walk', 42),
  ]),
  _SampleDay('2026-12-10', Mood.tired, <_SampleLog>[
    _SampleLog.note(
      'l8',
      23,
      20,
      'Long shift. Too tired to write much. Tea and bed.',
    ),
  ]),
  _SampleDay('2026-12-08', Mood.anxious, <_SampleLog>[
    _SampleLog.note(
      'l9',
      18,
      15,
      'Interview tomorrow. Practised the answers out loud on the bus home.',
    ),
    _SampleLog.voice('l10', 22, 40, "Can't sleep", 125),
  ]),
  _SampleDay('2026-12-05', Mood.love, <_SampleLog>[
    _SampleLog.video('l11', 13, 30, "Gran's birthday lunch", 52),
    _SampleLog.note(
      'l12',
      21,
      0,
      "Gran laughed so hard at Dad's story she had to put her fork down.",
    ),
  ]),
  _SampleDay('2026-12-01', Mood.hopeful, <_SampleLog>[
    _SampleLog.note(
      'l13',
      8,
      0,
      'New month. Wrote three small goals on the fridge.',
    ),
  ]),
  _SampleDay('2026-11-29', Mood.happy, <_SampleLog>[
    _SampleLog.note(
      'l14',
      10,
      15,
      'Coffee on the dock at the lake. Mum called and we talked for an hour.',
    ),
    _SampleLog.note('l15', 18, 20, 'Back from the lake, sunburnt and happy.'),
  ]),
  _SampleDay('2026-11-22', Mood.sad, <_SampleLog>[
    _SampleLog.note(
      'l16',
      21,
      30,
      'Said goodbye to the old car today. Silly to miss a car this much.',
    ),
  ]),
  _SampleDay('2026-11-17', Mood.grateful, <_SampleLog>[
    _SampleLog.note(
      'l17',
      16,
      0,
      'Planted the bulbs along the back fence before the frost.',
    ),
    _SampleLog.video('l18', 16, 30, 'Bulbs in', 21),
  ]),
  _SampleDay('2026-11-09', Mood.angry, <_SampleLog>[
    _SampleLog.voice('l19', 18, 50, 'The bus, again', 107),
    _SampleLog.note(
      'l20',
      19,
      30,
      'Missed the last bus by ten seconds. Walked the whole way home in the rain.',
    ),
  ]),
  _SampleDay('2026-10-31', Mood.happy, <_SampleLog>[
    _SampleLog.video('l21', 19, 15, 'Pumpkins on the step', 33),
  ]),
  _SampleDay('2026-10-18', Mood.calm, <_SampleLog>[
    _SampleLog.note(
      'l22',
      15,
      0,
      'Read in the garden until the light went. The maple is nearly bare.',
    ),
  ]),
  _SampleDay('2026-10-03', Mood.grateful, <_SampleLog>[
    _SampleLog.video('l23', 16, 30, 'First swim of autumn at the lake', 70),
    _SampleLog.note(
      'l24',
      20,
      10,
      'Cold water, warm towel, hot chips after. A perfect day.',
    ),
  ]),
  _SampleDay('2026-09-12', Mood.warm, <_SampleLog>[
    _SampleLog.voice('l25', 9, 0, 'Market morning', 58),
    _SampleLog.note(
      'l26',
      13,
      0,
      'Bought too many tomatoes at the market again.',
    ),
  ]),
  _SampleDay('2026-08-22', Mood.hopeful, <_SampleLog>[
    _SampleLog.note(
      'l27',
      6,
      40,
      'Up before the alarm. Ran the long loop by the river for the first time.',
    ),
  ]),
  _SampleDay('2026-07-19', null, <_SampleLog>[
    _SampleLog.note('l28', 8, 12, 'Watered the roses.'),
    _SampleLog.voice('l29', 18, 12, 'Evening in the garden', 4),
  ]),
  _SampleDay('2026-06-02', Mood.hopeful, <_SampleLog>[
    _SampleLog.note(
      'l30',
      7,
      0,
      "First morning writing things down. Let's see if it sticks.",
    ),
  ]),
];

DateTime _localDateOf(String date) {
  final List<int> parts = date.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

Entry _entryOf(_SampleLog log, String dayId, DateTime date) {
  final int at = DateTime(
    date.year,
    date.month,
    date.day,
    log.hour,
    log.minute,
  ).millisecondsSinceEpoch;
  final bool isNote = log.type == EntryType.text;
  final int? lengthSeconds = log.lengthSeconds;
  return Entry(
    id: log.id,
    dayId: dayId,
    type: log.type,
    textContent: isNote ? log.text : null,
    title: isNote ? null : log.text,
    durationMs: lengthSeconds == null ? null : lengthSeconds * 1000,
    createdAt: at,
    updatedAt: at,
  );
}

FindSampleJournal findSampleJournal() {
  final List<Day> days = <Day>[];
  final List<Entry> entries = <Entry>[];
  for (final _SampleDay sample in _sampleDays) {
    final DateTime date = _localDateOf(sample.date);
    final String dayId = 'day-${sample.date}';
    final int at = date.millisecondsSinceEpoch;
    days.add(
      Day(
        id: dayId,
        date: sample.date,
        mood: sample.mood,
        createdAt: at,
        updatedAt: at,
      ),
    );
    for (final _SampleLog log in sample.logs) {
      entries.add(_entryOf(log, dayId, date));
    }
  }
  return (
    days: List<Day>.unmodifiable(days),
    entries: List<Entry>.unmodifiable(entries),
  );
}
