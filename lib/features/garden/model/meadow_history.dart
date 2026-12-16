import 'package:flutter/foundation.dart';

@immutable
class MeadowHistory {
  MeadowHistory._(Iterable<int> candidates, this.position)
    : candidates = List<int>.unmodifiable(candidates);

  factory MeadowHistory.start() => MeadowHistory._(const <int>[0], 0);

  final List<int> candidates;
  final int position;

  int get current => candidates[position];

  bool get canGoBack => position > 0;

  bool get canGoForward => position < candidates.length - 1;

  MeadowHistory shuffled(int candidateIndex) =>
      MeadowHistory._(<int>[...candidates, candidateIndex], candidates.length);

  MeadowHistory previous() =>
      canGoBack ? MeadowHistory._(candidates, position - 1) : this;

  MeadowHistory next() =>
      canGoForward ? MeadowHistory._(candidates, position + 1) : this;

  @override
  bool operator ==(Object other) =>
      other is MeadowHistory &&
      other.position == position &&
      listEquals(other.candidates, candidates);

  @override
  int get hashCode => Object.hash(position, Object.hashAll(candidates));
}
