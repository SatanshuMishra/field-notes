import 'package:field_notes/features/garden/render/meadow_motion.dart';
import 'package:field_notes/features/garden/scene/meadow_falls.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';

const double _tolerance = 1e-9;

const MeadowDroplet _droplet = MeadowDroplet(
  dx: 4,
  rise: 20,
  duration: 2,
  delay: -0.5,
);
const MeadowPuff _puff = MeadowPuff(rise: 20, duration: 6, delay: 0);
const MeadowFallRing _firstRing = MeadowFallRing(delay: 0);
const MeadowFallRing _secondRing = MeadowFallRing(delay: -1.7);

double _easeOut(double t) => Curves.easeOut.transform(t);

void _expectOffset(Offset actual, Offset expected) {
  expect(actual.dx, closeTo(expected.dx, _tolerance));
  expect(actual.dy, closeTo(expected.dy, _tolerance));
}

void main() {
  test('a droplet rises and fades on its own loop', () {
    final ({Offset offset, double opacity}) start = meadowDropletAt(
      _droplet,
      -0.5,
    );
    _expectOffset(start.offset, Offset.zero);
    expect(start.opacity, closeTo(0, _tolerance));

    expect(meadowDropletAt(_droplet, -0.2).opacity, closeTo(0.95, _tolerance));

    final ({Offset offset, double opacity}) half = meadowDropletAt(
      _droplet,
      0.5,
    );
    _expectOffset(half.offset, const Offset(4, -20) * _easeOut(0.5));
    expect(
      half.opacity,
      closeTo(0.95 * (1 - _easeOut((0.5 - 0.15) / 0.85)), _tolerance),
    );

    final ({Offset offset, double opacity}) loop = meadowDropletAt(
      _droplet,
      2.5,
    );
    _expectOffset(loop.offset, half.offset);
    expect(loop.opacity, closeTo(half.opacity, _tolerance));
  });

  test('a puff swells, rises and fades', () {
    final ({double scale, Offset offset, double opacity}) start = meadowPuffAt(
      _puff,
      0,
    );
    expect(start.scale, closeTo(0.6, _tolerance));
    expect(start.offset.dy, closeTo(0, _tolerance));
    expect(start.opacity, closeTo(0, _tolerance));

    expect(meadowPuffAt(_puff, 1.5).opacity, closeTo(0.6, _tolerance));

    final ({double scale, Offset offset, double opacity}) half = meadowPuffAt(
      _puff,
      3,
    );
    expect(half.scale, closeTo(0.6 + 1.1 * _easeOut(0.5), _tolerance));
    expect(half.offset.dy, closeTo(-20 * _easeOut(0.5), _tolerance));
  });

  test('the rings spread from the foot on a 3.4 second loop', () {
    final ({double scale, double opacity}) start = meadowRingAt(_firstRing, 0);
    expect(start.scale, closeTo(0.3, _tolerance));
    expect(start.opacity, closeTo(0, _tolerance));
    expect(meadowRingAt(_firstRing, 0.34).opacity, closeTo(0.85, _tolerance));
    expect(meadowRingAt(_firstRing, 2.04).opacity, closeTo(0, _tolerance));

    final ({double scale, double opacity}) second = meadowRingAt(
      _secondRing,
      0,
    );
    final ({double scale, double opacity}) firstLater = meadowRingAt(
      _firstRing,
      1.7,
    );
    expect(second.scale, closeTo(firstLater.scale, _tolerance));
    expect(second.opacity, closeTo(firstLater.opacity, _tolerance));

    for (final double seconds in <double>[0, 0.34, 1.7, 2.04]) {
      for (final MeadowFallRing ring in <MeadowFallRing>[
        _firstRing,
        _secondRing,
      ]) {
        final double turns = (seconds - ring.delay) / 3.4;
        final double phase = turns - turns.floorToDouble();
        expect(
          meadowRingAt(ring, seconds).scale,
          closeTo(0.3 + 1.2 * _easeOut(phase), _tolerance),
          reason: 'delay ${ring.delay} at $seconds',
        );
      }
    }
  });

  test('with reduce motion the falls keep still', () {
    for (final double seconds in <double>[0, 5.3]) {
      final ({Offset offset, double opacity}) droplet = meadowDropletAt(
        _droplet,
        seconds,
        still: true,
      );
      expect(droplet.opacity, 0, reason: 'droplet at $seconds');
      expect(droplet.offset, Offset.zero, reason: 'droplet at $seconds');

      final ({double scale, Offset offset, double opacity}) puff = meadowPuffAt(
        _puff,
        seconds,
        still: true,
      );
      expect(puff.opacity, 0, reason: 'puff at $seconds');
      expect(
        puff,
        meadowPuffAt(_puff, 0, still: true),
        reason: 'puff at $seconds',
      );

      for (final MeadowFallRing ring in <MeadowFallRing>[
        _firstRing,
        _secondRing,
      ]) {
        final ({double scale, double opacity}) pose = meadowRingAt(
          ring,
          seconds,
          still: true,
        );
        expect(pose.scale, 1, reason: 'ring ${ring.delay} at $seconds');
        expect(pose.opacity, 0.35, reason: 'ring ${ring.delay} at $seconds');
      }
    }
  });
}
