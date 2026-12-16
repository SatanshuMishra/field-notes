import 'package:flutter/widgets.dart';

import '../tokens/tokens.dart';
import 'log_drawing_paths.dart';

enum LogDrawingKind { note, voice, video }

enum LogDrawingCut { small, smallOnRose, large, planted }

enum LogDrawingInkKind { mark, call, colour }

@immutable
final class LogDrawingInk {
  const LogDrawingInk(this.kind, this.colour);

  factory LogDrawingInk.parse(String source) => switch (source) {
    'mark' => const LogDrawingInk(LogDrawingInkKind.mark, null),
    'call' => const LogDrawingInk(LogDrawingInkKind.call, null),
    _ when _hexColour.hasMatch(source) => LogDrawingInk(
      LogDrawingInkKind.colour,
      Color(0xFF000000 | int.parse(source.substring(1), radix: 16)),
    ),
    _ => throw FormatException('Unknown log drawing colour "$source"'),
  };

  static final RegExp _hexColour = RegExp(r'^#[0-9A-Fa-f]{6}$');

  final LogDrawingInkKind kind;
  final Color? colour;

  @override
  bool operator ==(Object other) =>
      other is LogDrawingInk && other.kind == kind && other.colour == colour;

  @override
  int get hashCode => Object.hash(kind, colour);
}

@immutable
final class LogDrawingPath {
  const LogDrawingPath({
    required this.d,
    required this.ink,
    required this.opacity,
  });

  final String d;
  final LogDrawingInk ink;
  final double opacity;
}

@immutable
final class LogDrawingArt {
  const LogDrawingArt({
    required this.viewBox,
    required this.paths,
    required this.foot,
  });

  final Size viewBox;
  final List<LogDrawingPath> paths;
  final Offset? foot;
}

const Color logDrawingCallColour = Color(0xFFC95F72);
const Color logDrawingMarkOnRose = Color(0xFFFFFFFF);

final Map<String, LogDrawingArt> _artCache = <String, LogDrawingArt>{};

LogDrawingArt logDrawingArt(LogDrawingKind kind, LogDrawingCut cut) {
  final String key = '${cut.name}.${kind.name}';
  final LogDrawingArtRecord? record = logDrawingPathData[key];
  if (record == null) {
    throw ArgumentError('No ${kind.name} drawing is cut ${cut.name}');
  }
  return _artCache.putIfAbsent(key, () => _artFrom(record));
}

LogDrawingArt _artFrom(LogDrawingArtRecord record) {
  final double? footX = record.footX;
  final double? footY = record.footY;
  return LogDrawingArt(
    viewBox: Size(record.width, record.height),
    foot: footX == null || footY == null ? null : Offset(footX, footY),
    paths: List<LogDrawingPath>.unmodifiable(
      record.paths.map(
        (LogDrawingPathRecord path) => LogDrawingPath(
          d: path.$1,
          ink: LogDrawingInk.parse(path.$2),
          opacity: path.$3,
        ),
      ),
    ),
  );
}

final Map<String, List<Path>> _pathCache = <String, List<Path>>{};

List<Path> _parsedPaths(LogDrawingKind kind, LogDrawingCut cut) {
  final String key = '${cut.name}.${kind.name}';
  return _pathCache.putIfAbsent(
    key,
    () => List<Path>.unmodifiable(
      logDrawingArt(
        kind,
        cut,
      ).paths.map((LogDrawingPath path) => parseLogDrawingPath(path.d)),
    ),
  );
}

final RegExp _pathToken = RegExp(r'([MQZ])|(-?\d+(?:\.\d+)?)');

Path parseLogDrawingPath(String d) {
  final Path path = Path();
  final List<double> numbers = <double>[];
  String? command;

  void flush() {
    final String? current = command;
    if (current == null) {
      return;
    }
    switch (current) {
      case 'M' when numbers.length == 2:
        path.moveTo(numbers[0], numbers[1]);
      case 'Q' when numbers.length == 4:
        path.quadraticBezierTo(numbers[0], numbers[1], numbers[2], numbers[3]);
      case 'Z' when numbers.isEmpty:
        path.close();
      default:
        throw FormatException('Malformed $current in log drawing path');
    }
    numbers.clear();
  }

  int consumed = 0;
  for (final RegExpMatch match in _pathToken.allMatches(d)) {
    if (d.substring(consumed, match.start).trim().isNotEmpty) {
      throw FormatException('Unexpected text in log drawing path');
    }
    consumed = match.end;
    final String? letter = match.group(1);
    if (letter != null) {
      flush();
      command = letter;
    } else {
      numbers.add(double.parse(match.group(2)!));
    }
  }
  if (d.substring(consumed).trim().isNotEmpty) {
    throw FormatException('Unexpected text in log drawing path');
  }
  flush();
  return path;
}

class LogDrawing extends StatelessWidget {
  const LogDrawing({
    super.key,
    required this.kind,
    required this.cut,
    this.width,
    this.height,
  });

  final LogDrawingKind kind;
  final LogDrawingCut cut;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final LogDrawingArt art = logDrawingArt(kind, cut);
    final Size viewBox = art.viewBox;
    final double ratio = viewBox.width / viewBox.height;
    final double drawnWidth =
        width ?? (height != null ? height! * ratio : viewBox.width);
    final double drawnHeight = height ?? drawnWidth / ratio;
    final Color mark = cut == LogDrawingCut.smallOnRose
        ? logDrawingMarkOnRose
        : context.colors.ink;
    return ExcludeSemantics(
      child: SizedBox(
        width: drawnWidth,
        height: drawnHeight,
        child: CustomPaint(
          painter: _LogDrawingPainter(
            art: art,
            paths: _parsedPaths(kind, cut),
            mark: mark,
          ),
        ),
      ),
    );
  }
}

class _LogDrawingPainter extends CustomPainter {
  const _LogDrawingPainter({
    required this.art,
    required this.paths,
    required this.mark,
  });

  final LogDrawingArt art;
  final List<Path> paths;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(
      size.width / art.viewBox.width,
      size.height / art.viewBox.height,
    );
    final Paint paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < paths.length; i++) {
      final LogDrawingPath source = art.paths[i];
      paint.color = _colourOf(source.ink)
          .withAlpha((source.opacity * 255).round());
      canvas.drawPath(paths[i], paint);
    }
  }

  Color _colourOf(LogDrawingInk ink) => switch (ink.kind) {
    LogDrawingInkKind.mark => mark,
    LogDrawingInkKind.call => logDrawingCallColour,
    LogDrawingInkKind.colour => ink.colour!,
  };

  @override
  bool shouldRepaint(_LogDrawingPainter oldDelegate) =>
      oldDelegate.art != art || oldDelegate.mark != mark;
}
