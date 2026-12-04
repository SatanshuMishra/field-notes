import 'dart:math' as math;

double openingClamp01(double value) => value.clamp(0.0, 1.0).toDouble();

double openingProgress(double t, double from, double to) =>
    to <= from ? (t >= to ? 1 : 0) : openingClamp01((t - from) / (to - from));

double openingEaseInOutCubic(double t) =>
    t < 0.5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3) / 2;

double openingEaseOutCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();

double openingEaseOut(double t) => 1 - (1 - t) * (1 - t);

double openingEaseInOutSine(double t) => -(math.cos(math.pi * t) - 1) / 2;
