import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:field_notes/features/garden/engine/meadow_kept_background.dart';
import 'package:field_notes/features/garden/season/season.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/garden/support/image_count.dart';
import 'support/meadow_shot.dart';

const Size _phone = Size(540, 1140);
const Size _desktop = Size(1280, 720);
const int _growth = 300;
const int _slight = 4;
const int _furthest = 64;
const double _mostChanged = 0.001;
const int _settling = 16;
const int _strips = 5;
const SeasonMoment _summer = SeasonMoment.settled(Season.summer);
const SeasonMoment _winter = SeasonMoment.settled(Season.winter);
const SeasonMoment _snowing = SeasonMoment(
  season: Season.autumn,
  next: Season.winter,
  turn: 0.62,
);

typedef _Look = ({int hour, SeasonMoment season});

const List<_Look> _looks = <_Look>[
  (hour: 18, season: _summer),
  (hour: 6, season: _winter),
  (hour: 1, season: _snowing),
];

MeadowScreen _screen({required bool rolls}) =>
    MeadowScreen(() => (ratio: 1, origin: Offset.zero, rolls: rolls));

Future<Uint8List> _take(
  MeadowShot shot,
  _Look look,
  double time, [
  MeadowScreen? screen,
]) => shot.take(
  hour: look.hour,
  season: look.season,
  time: time,
  growthPoint: _growth,
  screen: screen,
);

int _apart(Uint8List a, Uint8List b, int pixel) =>
    <int>[for (int i = pixel * 4; i < pixel * 4 + 3; i++) (a[i] - b[i]).abs()]
        .reduce(math.max);

void main() {
  for (final (String name, Size box, bool rolls) in <(String, Size, bool)>[
    ('a phone', _phone, true),
    ('a desktop', _desktop, false),
  ]) {
    test(
      'the kept background on $name looks like the one drawn whole',
      () async {
        final MeadowShot shot = await MeadowShot.open(box);
        final MeadowScreen screen = _screen(rolls: rolls);
        double time = 20;
        for (final _Look look in _looks) {
          for (int i = 0; i < _settling; i++) {
            time += 1 / 60;
            await _take(shot, look, time, screen);
          }
          final Uint8List kept = await _take(shot, look, time, screen);
          final Uint8List whole = await _take(shot, look, time);
          int changed = 0;
          int furthest = 0;
          for (int pixel = 0; pixel < kept.length ~/ 4; pixel++) {
            final int apart = _apart(kept, whole, pixel);
            furthest = math.max(furthest, apart);
            changed += apart > _slight ? 1 : 0;
          }
          expect(
            changed / (kept.length / 4),
            lessThan(_mostChanged),
            reason: '$look',
          );
          expect(furthest, lessThan(_furthest), reason: '$look');
        }
      },
      timeout: Timeout.none,
    );

    test('the background on $name is drawn once and then reused', () async {
      final MeadowShot shot = await MeadowShot.open(box);
      final MeadowScreen screen = _screen(rolls: rolls);
      for (int i = 0; i < _settling; i++) {
        await _take(shot, _looks.first, 20 + i / 60, screen);
      }
      final ImageCount count = ImageCount()..start();
      addTearDown(count.stop);
      await _take(shot, _looks.first, 20 + _settling / 60, screen);
      final int painted = count.created;
      for (int i = 1; i <= 10; i++) {
        await _take(shot, _looks.first, 20 + (_settling + i) / 60, screen);
      }
      expect(count.created - painted, 10 * painted);
      expect(painted, 1);
    }, timeout: Timeout.none);
  }

  for (final bool rolls in <bool>[true, false]) {
    test(
      'a pan by part of a pixel leaves no bare edge when rolls is $rolls',
      () async {
        final MeadowShot shot = await MeadowShot.open(_phone);
        final int width = _phone.width.round();
        for (final double shift in <double>[0.5, 0.6, 0.7, -0.6]) {
          final MeadowScreen screen = _screen(rolls: rolls);
          Uint8List panned = Uint8List(0);
          for (int i = 0; i < 2 * _settling; i++) {
            panned = await shot.take(
              time: 20 + i / 60,
              screen: screen,
              shift: i < _settling ? 0 : shift,
            );
          }
          shot.engine.release(screen);
          expect(
            <int>[
              for (int y = 0; y < _phone.height - 2; y++)
                for (final int x in <int>[0, width - 1])
                  if (panned[(y * width + x) * 4 + 3] < 255) y,
            ],
            isEmpty,
            reason: 'a shift of $shift',
          );
        }
      },
      timeout: Timeout.none,
    );
  }

  test('sunbeams go with a sun that leaves the view', () async {
    final MeadowShot shot = await MeadowShot.open(const Size(420, 900));
    final MeadowScreen screen = _screen(rolls: false);
    const double shift = -500;
    for (int i = 0; i < _settling; i++) {
      await shot.take(
        hour: 24,
        time: 20 + i / 60,
        screen: screen,
        shift: shift,
      );
    }
    Uint8List kept = Uint8List(0);
    for (int i = 0; i < _settling; i++) {
      kept = await shot.take(
        hour: 14,
        time: 21 + i / 60,
        screen: screen,
        shift: shift,
      );
    }
    final Uint8List whole = await shot.take(
      hour: 14,
      time: 21 + (_settling - 1) / 60,
      shift: shift,
    );
    expect(<int>[
      for (int pixel = 0; pixel < kept.length ~/ 4; pixel++)
        if (_apart(kept, whole, pixel) > _slight) pixel,
    ], hasLength(lessThan(kept.length / 4 * _mostChanged)));
  }, timeout: Timeout.none);

  test('a covered page lets go of its kept background', () async {
    final MeadowShot shot = await MeadowShot.open(_phone);
    final MeadowScreen page = _screen(rolls: true);
    final MeadowScreen full = _screen(rolls: true);
    for (int i = 0; i < 2 * _settling; i++) {
      await _take(shot, _looks.first, 20 + i / 60, full);
    }
    final int one = shot.engine.heldBytes;
    for (int i = 0; i < _settling; i++) {
      await _take(shot, _looks.first, 21 + i / 60, page);
    }
    for (int i = 0; i < _settling; i++) {
      await _take(shot, _looks.first, 22 + i / 60, full);
    }
    expect(shot.engine.heldBytes, one);
  }, timeout: Timeout.none);

  test('a phone never shows part of the next background', () async {
    final MeadowShot shot = await MeadowShot.open(_phone);
    final MeadowScreen screen = _screen(rolls: true);
    const _Look noon = (hour: 18, season: _summer);
    const _Look night = (hour: 6, season: _winter);
    for (int i = 0; i < _settling; i++) {
      await _take(shot, noon, 20 + i / 60, screen);
    }
    final Uint8List before = await _take(shot, noon, 20.3, screen);
    final List<Uint8List> frames = <Uint8List>[
      for (int i = 0; i < _settling; i++)
        await _take(shot, night, 20.3 + i / 60, screen),
    ];
    final int width = _phone.width.round();
    final List<int> heights = <int>[2, 200, 460];
    final List<List<bool>> turned = <List<bool>>[
      for (final Uint8List frame in frames)
        <bool>[
          for (final int y in heights)
            _apart(frame, before, y * width + 3) >
                _apart(frame, frames.last, y * width + 3),
        ],
    ];
    for (final List<bool> zones in turned) {
      expect(zones.toSet(), hasLength(1), reason: '$turned');
    }
    expect(
      turned.indexWhere((List<bool> zones) => zones.first),
      _strips - 1,
      reason: '$turned',
    );
  }, timeout: Timeout.none);

  test(
    'a phone draws the lake reflection once for each next background',
    () async {
      final MeadowShot shot = await MeadowShot.open(_phone);
      final MeadowScreen screen = _screen(rolls: true);
      for (int i = 0; i < _settling; i++) {
        await _take(shot, _looks.first, 20 + i / 60, screen);
      }
      for (final int hour in <int>[13, 14, 15]) {
        final int before = shot.engine.reflectionsMade;
        for (int i = 0; i < _strips; i++) {
          await _take(shot, (hour: hour, season: _summer), 21 + i / 60, screen);
        }
        expect(shot.engine.reflectionsMade - before, 1);
      }
    },
    timeout: Timeout.none,
  );

  test('a still frame and a closed page hold no kept background', () async {
    final MeadowShot shot = await MeadowShot.open(_phone);
    final MeadowScreen screen = _screen(rolls: true);
    await _take(shot, _looks.first, 20);
    final int bare = shot.engine.heldBytes;
    for (int i = 0; i < _settling; i++) {
      await _take(shot, _looks.first, 20 + i / 60, screen);
    }
    expect(shot.engine.heldBytes, greaterThan(bare));
    await _take(shot, _looks.first, 0, screen);
    expect(shot.engine.heldBytes, bare);
    for (int i = 0; i < _settling; i++) {
      await _take(shot, _looks.first, 21 + i / 60, screen);
    }
    expect(shot.engine.heldBytes, greaterThan(bare));
    shot.engine.release(screen);
    expect(shot.engine.heldBytes, bare);
  }, timeout: Timeout.none);
}
