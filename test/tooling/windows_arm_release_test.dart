import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _workflowPath = '.github/workflows/release.yml';
const String _installerPath = 'tool/release/windows/field_notes.iss';
const String _x64File = 'field-notes-<version>-windows-x64-setup.exe';
const String _armFile = 'field-notes-<version>-windows-arm64-setup.exe';

String _workflow() => File(_workflowPath).readAsStringSync();

String _job(String workflow, String name) {
  final List<String> lines = workflow.split('\n');
  final int jobs = lines.indexOf('jobs:');
  expect(jobs, isNot(-1), reason: 'release.yml must declare jobs:');
  final int start = lines.indexOf('  $name:', jobs);
  expect(start, isNot(-1), reason: 'release.yml must declare a $name job');
  final int end = lines.indexWhere(
    (String line) => RegExp(r'^ {0,2}\S').hasMatch(line),
    start + 1,
  );
  return lines.sublist(start, end == -1 ? lines.length : end).join('\n');
}

List<String> _steps(String job) {
  final int start = job.indexOf('\n    steps:\n');
  expect(start, isNot(-1), reason: 'every job must declare steps:');
  return job
      .substring(start)
      .split(RegExp(r'^(?=      - )', multiLine: true))
      .skip(1)
      .map((String candidate) => candidate.trimRight())
      .toList();
}

int _stepIndex(List<String> steps, String needle) {
  final int index = steps.indexWhere(
    (String candidate) => candidate.contains(needle),
  );
  expect(index, isNot(-1), reason: 'no step contains $needle');
  return index;
}

List<String> _buildCommands(String job) =>
    _steps(job)
        .where((String step) => step.contains('flutter build windows'))
        .map(
          (String step) => step
              .split('\n')
              .map((String line) => line.trim())
              .where((String line) => !line.startsWith('- name:'))
              .join('\n'),
        )
        .toList();

Map<String, String> _isccDefines(String step) => <String, String>{
  for (final RegExpMatch match in RegExp(r'"/D(\w+)=([^"]*)"').allMatches(step))
    match.group(1)!: match.group(2)!,
};

String _preprocess(String script, Map<String, String> settings) {
  final Map<String, String> values = <String, String>{
    for (final RegExpMatch match in RegExp(
      r'^#ifndef (\w+)\n  #define \1 "([^"]*)"\n#endif$',
      multiLine: true,
    ).allMatches(script))
      match.group(1)!: match.group(2)!,
    ...settings,
  };
  return script.replaceAllMapped(
    RegExp(r'\{#(\w+)\}'),
    (Match match) => values[match.group(1)!] ?? match.group(0)!,
  );
}

Map<String, List<String>> _sections(String script) {
  final List<RegExpMatch> headers = RegExp(
    r'^\[(\w+)\]$',
    multiLine: true,
  ).allMatches(script).toList();
  return <String, List<String>>{
    for (int index = 0; index < headers.length; index++)
      headers[index].group(1)!: script
          .substring(
            headers[index].end,
            index + 1 < headers.length
                ? headers[index + 1].start
                : script.length,
          )
          .split('\n')
          .map((String line) => line.trim())
          .where((String line) => line.isNotEmpty)
          .toList(),
  };
}

Map<String, String> _setup(String script) => <String, String>{
  for (final String line in _sections(script)['Setup']!)
    line.substring(0, line.indexOf('=')): line.substring(line.indexOf('=') + 1),
};

List<String> _sentences(String text) => text
    .split(RegExp(r'(?<=[.!?])\s+|\n'))
    .map((String sentence) => sentence.trim())
    .where((String sentence) => sentence.isNotEmpty)
    .toList();

void main() {
  test(
    'the ARM installer is built natively and packed with the ARM runtime',
    () {
      final String workflow = _workflow();
      final String arm = _job(workflow, 'windows-arm');
      final String x64 = _job(workflow, 'windows');
      expect(arm, contains('\n    runs-on: windows-11-arm\n'));
      expect(
        arm,
        contains('\n    defaults:\n      run:\n        shell: pwsh\n'),
      );
      expect(arm, isNot(contains('\n    if:')));

      final List<String> steps = _steps(arm);
      final int setup = _stepIndex(steps, 'uses: subosito/flutter-action@v2');
      final int switchSdk = _stepIndex(steps, 'update_dart_sdk.ps1');
      final int resolve = _stepIndex(steps, 'run: flutter pub get');
      final int runtime = _stepIndex(steps, 'Copy-Item');
      final int installer = _stepIndex(steps, 'run: iscc ');
      final int upload = _stepIndex(steps, 'uses: actions/upload-artifact@v7');
      final int lastBuild = steps.lastIndexWhere(
        (String step) => step.contains('flutter build windows'),
      );
      expect(switchSdk, greaterThan(setup));
      expect(resolve, greaterThan(switchSdk));
      expect(lastBuild, greaterThan(resolve));
      expect(runtime, greaterThan(lastBuild));
      expect(installer, greaterThan(runtime));
      expect(upload, steps.length - 1);

      final String flutter = steps[setup];
      expect(flutter, contains("flutter-version: '3.47.5'"));
      expect(flutter, contains('\n          architecture: x64\n'));
      final RegExpMatch? cacheKey = RegExp(
        r'^          cache-key: (.+)$',
        multiLine: true,
      ).firstMatch(flutter);
      expect(cacheKey, isNotNull, reason: 'the ARM job keeps its own cache');
      expect(cacheKey!.group(1), contains('arm64'));
      expect(x64, isNot(contains('cache-key:')));

      final String sdk = steps[switchSdk];
      expect(sdk, contains(r'bin\cache\engine-dart-sdk.stamp'));
      expect(sdk, contains(r'bin\cache\flutter_tools.snapshot'));
      expect(sdk, contains(r'bin\cache\flutter_tools.stamp'));
      expect(sdk, contains('Remove-Item'));
      expect(sdk, contains(r'bin\internal\update_dart_sdk.ps1'));
      expect(sdk, contains('flutter --version'));
      expect(sdk, contains(r'if ($LASTEXITCODE -ne 0) {'));
      expect(sdk, contains('dart --version'));
      expect(sdk, contains("-notmatch 'windows_arm64'"));
      expect('exit 1'.allMatches(sdk).length, greaterThanOrEqualTo(3));
      for (final String cached in <String>[
        r'bin\cache\engine-dart-sdk.stamp',
        r'bin\cache\flutter_tools.snapshot',
        r'bin\cache\flutter_tools.stamp',
      ]) {
        expect(
          sdk.indexOf(cached),
          lessThan(sdk.indexOf('Remove-Item')),
          reason: '$cached is removed before the SDK swap',
        );
      }
      expect(
        sdk.indexOf('Remove-Item'),
        lessThan(sdk.indexOf('update_dart_sdk.ps1')),
      );
      expect(
        sdk.indexOf('update_dart_sdk.ps1'),
        lessThan(sdk.indexOf('flutter --version')),
      );
      expect(
        sdk.indexOf('flutter --version'),
        lessThan(sdk.indexOf(r'$LASTEXITCODE')),
      );
      expect(
        sdk.indexOf(r'$LASTEXITCODE'),
        lessThan(sdk.indexOf('dart --version')),
      );

      expect(_buildCommands(arm), hasLength(2));
      expect(_buildCommands(arm), _buildCommands(x64));

      final String carry = steps[runtime];
      expect(carry, contains(r"'build\windows\arm64\runner\Release'"));
      expect(carry, contains('field_notes.exe'));
      expect(carry, contains(r"'VC\Redist\MSVC'"));
      expect(carry, contains("'arm64'"));
      expect(
        carry,
        contains(r"foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll')) {"),
      );
      expect(carry, isNot(contains('vcruntime140_1.dll')));
      expect(carry, isNot(contains('System32')));
      expect(carry, contains(r'if (-not (Test-Path -LiteralPath $source)) {'));
      expect('exit 1'.allMatches(carry).length, greaterThanOrEqualTo(3));

      final Map<String, String> defines = _isccDefines(steps[installer]);
      expect(
        defines['SourceDir'],
        r'$env:GITHUB_WORKSPACE\build\windows\arm64\runner\Release',
      );
      expect(
        defines['OutputBaseName'],
        r'field-notes-${{ steps.version.outputs.version }}-windows-arm64-setup',
      );
      expect(defines['Architectures'], 'arm64');
      expect(
        steps[installer],
        endsWith(r'tool\release\windows\field_notes.iss'),
      );

      expect(steps[upload], contains('\n          name: windows-arm64\n'));
      expect(steps[upload], contains('\n          path: dist/*.exe\n'));
      expect(steps[upload], endsWith('if-no-files-found: error'));

      final List<String> x64Steps = _steps(x64);
      expect(x64, contains('\n    runs-on: windows-latest\n'));
      final Map<String, String> x64Defines = _isccDefines(
        x64Steps[_stepIndex(x64Steps, 'run: iscc ')],
      );
      expect(x64Defines.containsKey('Architectures'), isFalse);
      expect(
        x64Defines['OutputBaseName'],
        r'field-notes-${{ steps.version.outputs.version }}-windows-x64-setup',
      );
      expect(
        x64Steps[_stepIndex(x64Steps, 'Copy-Item')],
        contains("'vcruntime140_1.dll'"),
      );
      expect(
        x64Steps[_stepIndex(x64Steps, 'uses: actions/upload-artifact@v7')],
        contains('\n          name: windows\n'),
      );
    },
  );

  test('a failed ARM build holds the release', () {
    final String release = _job(_workflow(), 'release');
    expect(
      release,
      contains('\n    needs: [macos, windows, windows-arm, android]\n'),
    );
    expect(release, isNot(contains('always()')));
    expect(release, isNot(contains('failure()')));
    expect(release, isNot(contains('cancelled()')));

    final List<String> steps = _steps(release);
    final int checksums = _stepIndex(steps, 'sha256sum');
    final int signing = _stepIndex(steps, 'dist/SHA256SUMS.txt.sig');
    final int publish = _stepIndex(steps, 'gh release create');
    expect(signing, greaterThan(checksums));
    expect(publish, greaterThan(signing));

    final String sums = steps[checksums];
    const String x64Sum = r'"field-notes-$VERSION-windows-x64-setup.exe"';
    const String armSum = r'"field-notes-$VERSION-windows-arm64-setup.exe"';
    expect(sums, contains('$x64Sum $armSum'));
    expect(sums, contains('> SHA256SUMS.txt'));
    expect(
      steps[signing],
      contains(
        r'bash tool/release/sign_update.sh "$key" dist/SHA256SUMS.txt '
        '> dist/SHA256SUMS.txt.sig',
      ),
    );

    final List<String> published =
        RegExp(r'^ {12}("?dist/\S+?)(?: \\)?$', multiLine: true)
            .allMatches(steps[publish])
            .map((RegExpMatch match) => match.group(1)!)
            .toList();
    final int x64 = published.indexOf(
      r'"dist/field-notes-$VERSION-windows-x64-setup.exe"',
    );
    expect(x64, isNot(-1));
    expect(
      published[x64 + 1],
      r'"dist/field-notes-$VERSION-windows-arm64-setup.exe"',
    );
  });

  test('the ARM installer replaces the version already installed', () {
    final String script = File(_installerPath).readAsStringSync();
    final List<String> armSteps = _steps(_job(_workflow(), 'windows-arm'));
    final Map<String, String> armDefines = _isccDefines(
      armSteps[_stepIndex(armSteps, 'run: iscc ')],
    );
    for (final String name in armDefines.keys) {
      expect(
        script,
        contains('#ifndef $name\n'),
        reason: 'the installer script must take /D$name as a setting',
      );
    }

    final String armScript = _preprocess(script, <String, String>{
      'Architectures': armDefines['Architectures']!,
    });
    final String x64Script = _preprocess(script, const <String, String>{});
    final Map<String, String> arm = _setup(armScript);
    final Map<String, String> x64 = _setup(x64Script);

    expect(arm['ArchitecturesAllowed'], 'arm64');
    expect(arm['ArchitecturesInstallIn64BitMode'], 'arm64');
    expect(x64['ArchitecturesAllowed'], 'x64compatible');
    expect(x64['ArchitecturesInstallIn64BitMode'], 'x64compatible');

    expect(arm.keys.toSet(), x64.keys.toSet());
    expect(
      <String>{
        for (final String key in arm.keys)
          if (arm[key] != x64[key]) key,
      },
      <String>{'ArchitecturesAllowed', 'ArchitecturesInstallIn64BitMode'},
    );
    expect(arm['AppId'], '{{221D3C8A-133F-4449-A299-0C4F9690F2A2}');
    expect(arm['DefaultDirName'], r'{localappdata}\Programs\Field Notes');

    final Map<String, List<String>> armSections = _sections(armScript);
    final Map<String, List<String>> x64Sections = _sections(x64Script);
    for (final String section in <String>['Files', 'Icons', 'Run', 'Code']) {
      expect(armSections[section], x64Sections[section]);
    }
    expect(
      armSections['Icons']!.single,
      contains(r'{autoprograms}\Field Notes'),
    );
  });

  test('the download notes say which Windows file to pick', () {
    for (final String path in <String>[
      'tool/release/release_notes.md',
      'README.md',
    ]) {
      final String text = File(path).readAsStringSync();
      final List<String> choice = _sentences(text)
          .where(
            (String sentence) =>
                sentence.contains(_x64File) && sentence.contains(_armFile),
          )
          .toList();
      expect(choice, hasLength(1), reason: '$path names both installers');
      final String sentence = choice.single;
      expect(
        sentence.indexOf('most PCs'),
        greaterThan(sentence.indexOf(_x64File)),
        reason: '$path says the x64 installer is for most PCs',
      );
      expect(
        sentence.indexOf('ARM processor'),
        greaterThan(sentence.indexOf(_armFile)),
        reason: '$path says the arm64 installer is for ARM PCs',
      );
      expect(sentence, contains('Snapdragon'));
      expect(text, contains('Settings > System > About'));
      expect(text, contains('System type'));
    }
  });
}
