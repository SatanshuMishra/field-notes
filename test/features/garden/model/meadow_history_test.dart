import 'package:field_notes/features/garden/model/meadow_history.dart';
import 'package:flutter_test/flutter_test.dart';

MeadowHistory _threeMeadows() =>
    MeadowHistory.start().shuffled(5).shuffled(9);

void main() {
  test('starts on the own meadow with no way back or forward', () {
    final MeadowHistory history = MeadowHistory.start();
    expect(history.candidates, <int>[0]);
    expect(history.position, 0);
    expect(history.current, 0);
    expect(history.canGoBack, isFalse);
    expect(history.canGoForward, isFalse);
  });

  test('shuffle adds a new meadow at the end and moves to it', () {
    final MeadowHistory first = MeadowHistory.start().shuffled(5);
    expect(first.candidates, <int>[0, 5]);
    expect(first.position, 1);
    expect(first.canGoBack, isTrue);
    expect(first.canGoForward, isFalse);
    final MeadowHistory second = first.shuffled(9);
    expect(second.candidates, <int>[0, 5, 9]);
    expect(second.position, 2);
    expect(second.current, 9);
  });

  test('shuffle from the middle keeps every meadow and moves to the new last '
      'one', () {
    final MeadowHistory middle = _threeMeadows().previous().previous();
    final MeadowHistory after = middle.shuffled(12);
    expect(after.candidates, <int>[0, 5, 9, 12]);
    expect(after.position, 3);
    expect(after.current, 12);
    expect(after.canGoForward, isFalse);
    expect(middle.position, 0);
    expect(middle.candidates, <int>[0, 5, 9]);
  });

  test('previous and next walk one step within the list', () {
    final MeadowHistory last = _threeMeadows();
    final MeadowHistory one = last.previous();
    final MeadowHistory zero = one.previous();
    final MeadowHistory backOne = zero.next();
    final MeadowHistory backTwo = backOne.next();
    expect(
      <int>[one.position, zero.position, backOne.position, backTwo.position],
      <int>[1, 0, 1, 2],
    );
    expect(
      <int>[one.current, zero.current, backOne.current, backTwo.current],
      <int>[5, 0, 5, 9],
    );
    expect(zero.previous(), zero);
    expect(last.next(), last);
  });

  test('candidates cannot be changed from outside', () {
    expect(() => MeadowHistory.start().candidates.add(3), throwsUnsupportedError);
  });
}
