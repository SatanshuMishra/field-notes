import 'dart:math' as math;
import 'dart:ui';

import 'package:field_notes/domain/models/models.dart';
import 'package:field_notes/features/capture/core/capture_date.dart';
import 'package:field_notes/features/garden/model/meadow_random.dart';
import 'package:field_notes/features/garden/model/meadow_year.dart';
import 'package:field_notes/features/garden/scene/meadow_terrain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/garden_harness.dart';

const int _year = 2025;
const int _ovalSamples = 48;

MeadowYear _yearWithSpruce() => MeadowYear.build(
  days: <Day>[
    for (int i = 0; i < 7; i++)
      dayOf(captureDateKey(DateTime(_year, 1, 41 + i)), mood: Mood.warm),
  ],
  entryCounts: const <String, int>{},
  year: _year,
  today: DateTime(_year + 1, 3, 1),
);

List<MeadowOldSpruce> _spruces() {
  final MeadowYear year = _yearWithSpruce();
  return <MeadowOldSpruce>[
    for (int key = 1; key <= 60; key++)
      buildMeadowTerrain(
        seed: meadowSeed(key * 7919, _year),
        year: year,
      ).forest.oldSpruce!,
  ];
}

List<Offset> _drawnPoints(MeadowOldSpruce spruce) {
  final Offset shift = Offset(spruce.x, spruce.y);
  return <Offset>[
    for (final MeadowShape shape in spruce.artAtOrigin)
      if (!shape.isStroke)
        ...switch (shape.geometry) {
          MeadowOutline(:final List<MeadowSegment> segments) => <Offset>[
            for (final MeadowSegment segment in segments)
              if (segment.verb != MeadowVerb.close) segment.to + shift,
          ],
          final MeadowEllipse oval => <Offset>[
            for (int i = 0; i < _ovalSamples; i++)
              oval.centre +
                  shift +
                  Offset(
                    oval.radiusX * math.cos(i / _ovalSamples * math.pi * 2),
                    oval.radiusY * math.sin(i / _ovalSamples * math.pi * 2),
                  ),
          ],
        },
  ];
}

Rect _drawnBounds(MeadowOldSpruce spruce) {
  final Offset shift = Offset(spruce.x, spruce.y);
  return <Rect>[
    for (final MeadowShape shape in spruce.artAtOrigin)
      if (!shape.isStroke)
        switch (shape.geometry) {
          MeadowOutline(:final List<MeadowSegment> segments) => _around(
            <Offset>[
              for (final MeadowSegment segment in segments)
                if (segment.verb != MeadowVerb.close) segment.to + shift,
            ],
          ),
          final MeadowEllipse oval => Rect.fromCenter(
            center: oval.centre + shift,
            width: oval.radiusX * 2,
            height: oval.radiusY * 2,
          ),
        },
  ].reduce((Rect a, Rect b) => a.expandToInclude(b));
}

Rect _around(List<Offset> points) => Rect.fromLTRB(
  points.map((Offset p) => p.dx).reduce(math.min),
  points.map((Offset p) => p.dy).reduce(math.min),
  points.map((Offset p) => p.dx).reduce(math.max),
  points.map((Offset p) => p.dy).reduce(math.max),
);

double _distanceToEdge(List<Offset> polygon, Offset point) {
  double nearest = double.infinity;
  for (int i = 0; i < polygon.length; i++) {
    final Offset a = polygon[i];
    final Offset b = polygon[(i + 1) % polygon.length];
    final Offset ab = b - a;
    final double length = ab.distanceSquared;
    final double t = length == 0
        ? 0
        : (((point - a).dx * ab.dx + (point - a).dy * ab.dy) / length).clamp(
            0.0,
            1.0,
          );
    nearest = math.min(nearest, (point - (a + ab * t)).distance);
  }
  return nearest;
}

void main() {
  test('the night outline covers every part of the spruce drawing', () {
    for (final MeadowOldSpruce spruce in _spruces()) {
      final List<Offset> clip = spruce.clip;
      final Path outline = Path()..addPolygon(clip, true);
      for (final Offset point in _drawnPoints(spruce)) {
        expect(
          outline.contains(point) || _distanceToEdge(clip, point) <= 0.5,
          isTrue,
          reason: 'spruce at ${spruce.x}, ${spruce.y} leaves $point outside',
        );
      }
    }
  });

  test('the night outline hugs the drawing', () {
    for (final MeadowOldSpruce spruce in _spruces()) {
      final Rect allowed = _drawnBounds(spruce).inflate(3);
      final Rect clip = _around(spruce.clip);
      expect(
        allowed.left <= clip.left &&
            allowed.top <= clip.top &&
            allowed.right >= clip.right &&
            allowed.bottom >= clip.bottom,
        isTrue,
        reason: 'spruce at ${spruce.x}, ${spruce.y}: $clip outside $allowed',
      );
    }
  });
}
