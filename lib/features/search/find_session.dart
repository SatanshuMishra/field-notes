import 'dart:async';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/state/journal_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show ProviderListenableSelect;
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'find_filter.dart';
import 'search_entries_provider.dart';

part 'find_session.g.dart';

enum FindMode { opening, results, changing }

@immutable
final class FindSessionState {
  FindSessionState({
    this.mode = FindMode.opening,
    FindPicks? chosen,
    FindPicks? applied,
    this.sort = FindSort.newestFirst,
  }) : chosen = chosen ?? FindPicks.none,
       applied = applied ?? FindPicks.none;

  final FindMode mode;
  final FindPicks chosen;
  final FindPicks applied;
  final FindSort sort;

  FindSessionState copyWith({
    FindMode? mode,
    FindPicks? chosen,
    FindPicks? applied,
    FindSort? sort,
  }) {
    return FindSessionState(
      mode: mode ?? this.mode,
      chosen: chosen ?? this.chosen,
      applied: applied ?? this.applied,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FindSessionState &&
          other.mode == mode &&
          other.chosen == chosen &&
          other.applied == applied &&
          other.sort == sort;

  @override
  int get hashCode => Object.hash(mode, chosen, applied, sort);

  @override
  String toString() =>
      'FindSessionState($mode, chosen: $chosen, applied: $applied, $sort)';
}

@immutable
final class FindJournal {
  FindJournal({required List<Day> days, required List<Entry> entries})
    : days = List<Day>.unmodifiable(days),
      entries = List<Entry>.unmodifiable(entries);

  final List<Day> days;
  final List<Entry> entries;

  bool get hasLogs => entries.isNotEmpty;
}

@Riverpod(keepAlive: true)
class FindSession extends _$FindSession {
  bool _listened = false;

  @override
  FindSessionState build() {
    ref
      ..onCancel(_onLastListenerGone)
      ..onResume(_onListenedAgain)
      ..onAddListener(_onListenedAgain);
    return FindSessionState();
  }

  void _onListenedAgain() => _listened = true;

  void _onLastListenerGone() {
    _listened = false;
    scheduleMicrotask(_leaveIfUnlistened);
  }

  void _leaveIfUnlistened() {
    if (!_listened && ref.mounted && state.mode == FindMode.changing) {
      state = state.copyWith(mode: FindMode.results);
    }
  }

  void toggleKind(EntryType kind) =>
      state = state.copyWith(chosen: state.chosen.toggleKind(kind));

  void toggleMood(Mood mood) =>
      state = state.copyWith(chosen: state.chosen.toggleMood(mood));

  void setWords(String words) =>
      state = state.copyWith(chosen: state.chosen.copyWith(words: words));

  void removeChosen(FindPick pick) =>
      state = state.copyWith(chosen: state.chosen.without(pick));

  void clearChosen() => state = state.copyWith(chosen: FindPicks.none);

  void setSort(FindSort sort) => state = state.copyWith(sort: sort);

  void show() {
    final FindPicks chosen = state.chosen;
    if (chosen.isEmpty) {
      return;
    }
    final FindJournal? journal = ref.read(findJournalProvider).value;
    if (journal == null) {
      return;
    }
    final FindResults found = findResults(
      journal.days,
      journal.entries,
      chosen,
      state.sort,
    );
    if (found.isEmpty) {
      return;
    }
    state = state.copyWith(mode: FindMode.results, applied: chosen);
  }

  void startChanging() =>
      state = state.copyWith(mode: FindMode.changing, chosen: state.applied);

  void cancelChanging() => state = state.copyWith(mode: FindMode.results);

  void clearAll() => state = FindSessionState(sort: state.sort);
}

@riverpod
AsyncValue<FindJournal> findJournal(Ref ref) {
  final AsyncValue<List<Day>> days = ref.watch(allDaysProvider);
  final AsyncValue<List<Entry>> entries = ref.watch(searchAllEntriesProvider);
  if (days case AsyncValue<List<Day>>(
    hasError: true,
    :final Object error,
    :final StackTrace stackTrace,
  )) {
    return AsyncError<FindJournal>(error, stackTrace);
  }
  if (entries case AsyncValue<List<Entry>>(
    hasError: true,
    :final Object error,
    :final StackTrace stackTrace,
  )) {
    return AsyncError<FindJournal>(error, stackTrace);
  }
  final List<Day>? dayList = days.value;
  final List<Entry>? entryList = entries.value;
  if (dayList == null || entryList == null) {
    return const AsyncLoading<FindJournal>();
  }
  return AsyncData<FindJournal>(FindJournal(days: dayList, entries: entryList));
}

@riverpod
AsyncValue<FindResults> findChosenResults(Ref ref) {
  final FindPicks chosen = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.chosen),
  );
  final FindSort sort = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.sort),
  );
  return ref
      .watch(findJournalProvider)
      .whenData(
        (FindJournal journal) =>
            findResults(journal.days, journal.entries, chosen, sort),
      );
}

@riverpod
AsyncValue<FindAvailability> findChipAvailability(Ref ref) {
  final FindPicks chosen = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.chosen),
  );
  return ref
      .watch(findJournalProvider)
      .whenData(
        (FindJournal journal) =>
            pickAvailability(journal.days, journal.entries, chosen),
      );
}

@riverpod
AsyncValue<FindResults> findAppliedResults(Ref ref) {
  final FindPicks applied = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.applied),
  );
  final FindSort sort = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.sort),
  );
  return ref
      .watch(findJournalProvider)
      .whenData(
        (FindJournal journal) =>
            findResults(journal.days, journal.entries, applied, sort),
      );
}

@riverpod
bool findAppliedEmpty(Ref ref) {
  final FindMode mode = ref.watch(
    findSessionProvider.select((FindSessionState state) => state.mode),
  );
  if (mode == FindMode.opening) {
    return false;
  }
  final FindResults? applied = ref.watch(findAppliedResultsProvider).value;
  return applied != null && applied.isEmpty;
}
