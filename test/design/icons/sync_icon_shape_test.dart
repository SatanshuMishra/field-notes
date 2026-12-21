import 'dart:ui' as ui;

import 'package:field_notes/design/icons/settings_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const double _arrowheadLength = 10;
const double _tolerance = 1e-6;

List<ui.PathMetric> _arrowheads() {
  final TestRecordingCanvas canvas = TestRecordingCanvas();
  const SettingsIconPainter(
    glyph: SettingsGlyph.flip,
    color: Colors.black,
  ).paint(canvas, const Size.square(SettingsIconPainter.viewBox));
  return <ui.PathMetric>[
    for (final RecordedInvocation call in canvas.invocations)
      if (call.invocation.memberName == #drawPath)
        for (final ui.PathMetric metric
            in (call.invocation.positionalArguments.first as Path)
                .computeMetrics())
          if ((metric.length - _arrowheadLength).abs() < _tolerance) metric,
  ];
}

void _expectPoint(Offset actual, Offset expected) {
  expect(actual.dx, closeTo(expected.dx, _tolerance));
  expect(actual.dy, closeTo(expected.dy, _tolerance));
}

void main() {
  test('both sync arrowheads sit on the ends of their arcs', () {
    final List<ui.PathMetric> heads = _arrowheads();

    expect(heads, hasLength(2));
    final List<List<Offset>> corners = <List<Offset>>[
      for (final ui.PathMetric head in heads)
        <Offset>[
          head.getTangentForOffset(0)!.position,
          head.getTangentForOffset(head.length / 2)!.position,
          head.getTangentForOffset(head.length)!.position,
        ],
    ];

    _expectPoint(corners[0][0], const Offset(21, 3));
    _expectPoint(corners[0][1], const Offset(21, 8));
    _expectPoint(corners[0][2], const Offset(16, 8));
    _expectPoint(corners[1][0], const Offset(3, 21));
    _expectPoint(corners[1][1], const Offset(3, 16));
    _expectPoint(corners[1][2], const Offset(8, 16));
  });
}
