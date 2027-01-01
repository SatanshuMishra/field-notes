import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const List<String> _oldFiles = <String>[
  'lib/features/garden/render/meadow_stage_painter.dart',
  'lib/features/garden/render/meadow_layers.dart',
];

const List<String> _oldNames = <String>[
  'MeadowStagePainter',
  'MeadowLayers(',
  'meadow_stage_painter.dart',
  'meadow_layers.dart',
];

void main() {
  test(
    'no file under lib defines or imports the old painter and layer baker',
    () {
      for (final String path in _oldFiles) {
        expect(File(path).existsSync(), isFalse, reason: path);
      }
      final List<File> sources =
          Directory('lib')
              .listSync(recursive: true, followLinks: false)
              .whereType<File>()
              .where((File file) => file.path.endsWith('.dart'))
              .toList()
            ..sort((File a, File b) => a.path.compareTo(b.path));
      expect(sources, isNotEmpty);
      final List<String> naming = <String>[
        for (final File source in sources)
          for (final String name in _oldNames)
            if (source.readAsStringSync().contains(name))
              '${source.path}: $name',
      ];
      expect(naming, isEmpty);
    },
  );
}
