import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:field_notes/features/garden/engine/meadow_background.dart';
import 'package:flutter_test/flutter_test.dart';

const int _highestMetalBuffer = 30;
final RegExp _metalBuffer = RegExp(r'\[\[buffer\((\d+)\)\]\]');
final RegExp _doLoop = RegExp(r'\bdo\s*\{');
final RegExp _shaderSection = RegExp(
  r'^  shaders:\r?\n((?: +- .+\r?\n)+)',
  multiLine: true,
);
final RegExp _listed = RegExp(r'- (\S+)');
const String _scene = 'shaders/meadow_scene.glsl';
final RegExp _packedName = RegExp(r'#define (\w+) uValues\[(\d+)\]');
final RegExp _packedLength = RegExp(r'uniform vec4 uValues\[(\d+)\];');

const Map<String, String> _hostPrefixes = <String, String>{
  'macos': 'darwin',
  'linux': 'linux',
  'windows': 'windows',
};

List<String> _shaders() {
  final String pubspec = File('pubspec.yaml').readAsStringSync();
  final String section = _shaderSection.firstMatch(pubspec)!.group(1)!;
  return <String>[
    for (final RegExpMatch match in _listed.allMatches(section))
      match.group(1)!,
  ];
}

File _impellerc() {
  final String name = Platform.isWindows ? 'impellerc.exe' : 'impellerc';
  final String? root = Platform.environment['FLUTTER_ROOT'];
  final Directory engines = Directory('$root/bin/cache/artifacts/engine');
  final String prefix = _hostPrefixes[Platform.operatingSystem]!;
  final List<File> candidates = <File>[
    File('${File(Platform.resolvedExecutable).parent.path}/$name'),
    if (root != null && engines.existsSync())
      for (final Directory host
          in engines.listSync().whereType<Directory>().where(
            (Directory at) => at.uri.pathSegments
                .lastWhere((String part) => part.isNotEmpty)
                .startsWith(prefix),
          ))
        File('${host.path}/$name'),
  ];
  return candidates.firstWhere(
    (File file) => file.existsSync(),
    orElse: () => throw StateError('no impellerc beside $candidates'),
  );
}

String _compiled(String shader, String stage) {
  final Directory out = Directory.systemTemp.createTempSync('meadow_shader');
  try {
    final File compiler = _impellerc();
    final File bundle = File('${out.path}/shader.iplr');
    final ProcessResult result = Process.runSync(compiler.path, <String>[
      '--runtime-stage-$stage',
      '--iplr',
      '--sl=${bundle.path}',
      '--spirv=${out.path}/shader.spirv',
      '--input=$shader',
      '--input-type=frag',
      '--include=${File(shader).parent.path}',
      '--include=${compiler.parent.path}/shader_lib',
    ]);
    expect(result.exitCode, 0, reason: '$shader: ${result.stderr}');
    return latin1.decode(bundle.readAsBytesSync());
  } finally {
    out.deleteSync(recursive: true);
  }
}

void main() {
  for (final String shader in _shaders()) {
    test('$shader fits the buffers Metal gives a shader', () {
      final String source = _compiled(shader, 'metal');
      expect(source, contains('#include <metal_stdlib>'));
      final List<int> buffers = <int>[
        for (final RegExpMatch match in _metalBuffer.allMatches(source))
          int.parse(match.group(1)!),
      ];
      expect(buffers, isNotEmpty);
      expect(buffers.reduce(math.max), lessThanOrEqualTo(_highestMetalBuffer));
    });

    test('$shader gives the Windows shader compiler no do loop', () {
      final String source = _compiled(shader, 'gles3');
      expect(source, contains('#version 300 es'));
      expect(_doLoop.allMatches(source).length, 0);
    });
  }

  test('each packed value is written to the slot the shader reads it from', () {
    final String scene = File(_scene).readAsStringSync();
    final Map<String, int> read = <String, int>{
      for (final RegExpMatch match in _packedName.allMatches(scene))
        match.group(1)!: int.parse(match.group(2)!),
    };
    final int length = int.parse(_packedLength.firstMatch(scene)!.group(1)!);
    expect(meadowValueSlots, read);
    expect(meadowValueSlots.values.toSet(), <int>{
      for (int slot = 0; slot < length; slot++) slot,
    });
  });
}
