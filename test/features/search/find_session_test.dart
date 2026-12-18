import 'dart:async';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/search/find_filter.dart';
import 'package:field_notes/features/search/find_session.dart';
import 'package:field_notes/features/search/search_entries_provider.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_sample_journal.dart';

Stream<T> _replaying<T>(T Function() latest, Stream<T> updates) =>
    Stream<T>.multi((MultiStreamController<T> controller) {
      controller.add(latest());
      final StreamSubscription<T> subscription = updates.listen(controller.add);
      controller.onCancel = subscription.cancel;
    });

final class _Journal {
  _Journal(this._days, this._entries) {
    container = ProviderContainer(
      overrides: [
        allDaysProvider.overrideWith(
          (Ref ref) => _replaying(() => _days, const Stream<List<Day>>.empty()),
        ),
        searchAllEntriesProvider.overrideWith(
          (Ref ref) => _replaying(() => _entries, _entryUpdates.stream),
        ),
      ],
    );
  }

  factory _Journal.sample() {
    final FindSampleJournal sample = findSampleJournal();
    return _Journal(sample.days, sample.entries);
  }

  final List<Day> _days;
  List<Entry> _entries;
  final StreamController<List<Entry>> _entryUpdates =
      StreamController<List<Entry>>.broadcast();
  late final ProviderContainer container;
  final List<ProviderSubscription<Object?>> _listeners =
      <ProviderSubscription<Object?>>[];

  FindSession get session => container.read(findSessionProvider.notifier);

  FindSessionState get state => container.read(findSessionProvider);

  FindResults? get applied => container.read(findAppliedResultsProvider).value;

  bool get appliedEmpty => container.read(findAppliedEmptyProvider);

  void listen() {
    _listeners.addAll(<ProviderSubscription<Object?>>[
      container.listen(findSessionProvider, (_, _) {}),
      container.listen(findChosenResultsProvider, (_, _) {}),
      container.listen(findChipAvailabilityProvider, (_, _) {}),
      container.listen(findAppliedResultsProvider, (_, _) {}),
      container.listen(findAppliedEmptyProvider, (_, _) {}),
    ]);
  }

  void closeListeners() {
    for (final ProviderSubscription<Object?> listener in _listeners) {
      listener.close();
    }
    _listeners.clear();
  }

  void emitEntries(List<Entry> entries) {
    _entries = entries;
    _entryUpdates.add(entries);
  }

  Future<void> settle(bool Function() ready) async {
    for (int turn = 0; turn < 50 && !ready(); turn++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(ready(), isTrue, reason: 'the journal never settled');
  }

  Future<void> loaded() =>
      settle(() => container.read(findJournalProvider).hasValue);

  void dispose() {
    closeListeners();
    container.dispose();
    unawaited(_entryUpdates.close());
  }
}

Future<_Journal> _openSample() async {
  final _Journal journal = _Journal.sample();
  journal.listen();
  await journal.loaded();
  return journal;
}

Future<_Journal> _appliedVoice() async {
  final _Journal journal = await _openSample();
  journal.session
    ..toggleKind(EntryType.voice)
    ..show();
  return journal;
}

Set<EntryType> _voice() => <EntryType>{EntryType.voice};

void main() {
  group('show, change and clear', () {
    test(
      'show refuses empty chosen picks or picks that find nothing',
      () async {
        final Day day = Day(
          id: 'day-2026-12-12',
          date: '2026-12-12',
          mood: Mood.calm,
          createdAt: 0,
          updatedAt: 0,
        );
        final _Journal journal = _Journal(
          <Day>[day],
          <Entry>[
            Entry(
              id: 'l6',
              dayId: day.id,
              type: EntryType.text,
              textContent: 'Walked down to the lake',
              createdAt: 0,
              updatedAt: 0,
            ),
          ],
        );
        addTearDown(journal.dispose);
        journal.listen();
        await journal.loaded();

        journal.session.show();
        expect(journal.state.mode, FindMode.opening);
        expect(journal.state.applied.isEmpty, isTrue);

        journal.session
          ..setWords('snow')
          ..show();
        expect(journal.state.mode, FindMode.opening);
        expect(journal.state.applied.isEmpty, isTrue);
      },
    );

    test('show applies the chosen picks and moves to the results', () async {
      final _Journal journal = await _openSample();
      addTearDown(journal.dispose);
      journal.session.toggleKind(EntryType.voice);
      expect(
        journal.container.read(findChosenResultsProvider).value!.logCount,
        6,
      );

      journal.session.show();

      expect(journal.state.applied, FindPicks(kinds: _voice()));
      expect(journal.state.mode, FindMode.results);
    });

    test('changing keeps the old picks until show', () async {
      final _Journal journal = await _appliedVoice();
      addTearDown(journal.dispose);

      journal.session
        ..startChanging()
        ..toggleMood(Mood.calm)
        ..cancelChanging();

      expect(journal.state.applied, FindPicks(kinds: _voice()));
      expect(journal.state.mode, FindMode.results);
    });

    test('show while changing applies the new picks', () async {
      final _Journal journal = await _appliedVoice();
      addTearDown(journal.dispose);

      journal.session
        ..startChanging()
        ..toggleMood(Mood.calm)
        ..show();

      expect(
        journal.state.applied,
        FindPicks(kinds: _voice(), moods: <Mood>{Mood.calm}),
      );
      expect(journal.state.mode, FindMode.results);
    });

    test('clear all starts again', () async {
      final _Journal journal = await _openSample();
      addTearDown(journal.dispose);
      journal.session
        ..toggleKind(EntryType.voice)
        ..toggleMood(Mood.calm)
        ..setWords('lake')
        ..show();
      expect(journal.state.mode, FindMode.results);

      journal.session.clearAll();

      expect(journal.state.mode, FindMode.opening);
      expect(journal.state.chosen.isEmpty, isTrue);
      expect(journal.state.applied.isEmpty, isTrue);
    });

    test('clear in the filters empties only the chosen picks', () async {
      final _Journal journal = await _appliedVoice();
      addTearDown(journal.dispose);

      journal.session
        ..startChanging()
        ..clearChosen();

      expect(journal.state.chosen.isEmpty, isTrue);
      expect(journal.state.applied, FindPicks(kinds: _voice()));
    });
  });

  group('results follow the journal', () {
    test('a new matching log joins the shown results', () async {
      final _Journal journal = await _appliedVoice();
      addTearDown(journal.dispose);
      expect(journal.applied!.logCount, 6);
      final FindSampleJournal sample = findSampleJournal();
      final int at = DateTime(2026, 12, 16, 22).millisecondsSinceEpoch;

      journal.emitEntries(<Entry>[
        ...sample.entries,
        Entry(
          id: 'l31',
          dayId: 'day-2026-12-16',
          type: EntryType.voice,
          title: 'Night thoughts',
          createdAt: at,
          updatedAt: at,
        ),
      ]);
      await journal.settle(() => journal.applied!.logCount == 7);

      expect(journal.applied!.logCount, 7);
      expect(journal.state.mode, FindMode.results);
    });

    test('shown results that empty out say so', () async {
      final Day day = Day(
        id: 'day-2026-12-12',
        date: '2026-12-12',
        mood: Mood.calm,
        createdAt: 0,
        updatedAt: 0,
      );
      final int at = DateTime(2026, 12, 12, 20).millisecondsSinceEpoch;
      final Entry voice = Entry(
        id: 'l7',
        dayId: day.id,
        type: EntryType.voice,
        title: 'Lake walk',
        createdAt: at,
        updatedAt: at,
      );
      final Entry note = Entry(
        id: 'l6',
        dayId: day.id,
        type: EntryType.text,
        textContent: 'Walked down to the lake',
        createdAt: at - 1000,
        updatedAt: at - 1000,
      );
      final _Journal journal = _Journal(<Day>[day], <Entry>[note, voice]);
      addTearDown(journal.dispose);
      journal.listen();
      await journal.loaded();
      journal.session
        ..toggleKind(EntryType.voice)
        ..show();
      expect(journal.applied!.logCount, 1);

      journal.emitEntries(<Entry>[note]);
      await journal.settle(() => journal.applied!.isEmpty);

      expect(journal.applied!.logCount, 0);
      expect(journal.appliedEmpty, isTrue);
      expect(journal.state.mode, FindMode.results);
    });
  });

  group('picks last while the app runs', () {
    test('leaving and coming back keeps the picks words and sort', () async {
      final _Journal journal = await _openSample();
      addTearDown(journal.dispose);
      journal.session
        ..toggleKind(EntryType.voice)
        ..setWords('lake')
        ..setSort(FindSort.oldestFirst)
        ..show();
      final FindSessionState before = journal.state;
      expect(before.mode, FindMode.results);

      journal.closeListeners();
      await Future<void>.delayed(Duration.zero);
      journal.listen();
      await journal.loaded();

      expect(journal.state, before);
      expect(journal.state.applied, FindPicks(kinds: _voice(), words: 'lake'));
      expect(journal.state.sort, FindSort.oldestFirst);
      expect(journal.state.mode, FindMode.results);
      expect(journal.applied!.logCount, 1);
    });

    test('leaving while changing returns to the results', () async {
      final _Journal journal = await _appliedVoice();
      addTearDown(journal.dispose);
      journal.session
        ..startChanging()
        ..toggleMood(Mood.calm);
      expect(journal.state.mode, FindMode.changing);

      journal.closeListeners();
      await Future<void>.delayed(Duration.zero);
      journal.listen();

      expect(journal.state.mode, FindMode.results);
      expect(journal.state.applied, FindPicks(kinds: _voice()));
      expect(journal.state.applied.moods, isNot(contains(Mood.calm)));
    });

    test('a new app run starts at the opening', () async {
      final _Journal journal = _Journal.sample();
      addTearDown(journal.dispose);

      expect(journal.state.mode, FindMode.opening);
      expect(journal.state.chosen.isEmpty, isTrue);
      expect(journal.state.applied.isEmpty, isTrue);
      expect(journal.state.sort, FindSort.newestFirst);
    });
  });
}
