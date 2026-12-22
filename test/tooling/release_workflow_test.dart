import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:field_notes/data/updates/release_verifier.dart';
import 'package:flutter_test/flutter_test.dart';

const String _tagGuard = "if: startsWith(github.ref, 'refs/tags/v')";
const String _pullRequestGuard =
    r"if: ${{ !startsWith(github.ref, 'refs/tags/v') }}";
const String _version = r'${{ steps.version.outputs.version }}';
const Map<String, String> _buildTargets = <String, String>{
  'macos': 'macos',
  'windows': 'windows',
  'android': 'apk',
};
const List<String> _signingSecrets = <String>[
  'ANDROID_KEYSTORE_BASE64',
  'ANDROID_KEYSTORE_PASSWORD',
  'ANDROID_KEY_ALIAS',
  'ANDROID_KEY_PASSWORD',
];
const String _signingError =
    '::error::Set the ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD, '
    'ANDROID_KEY_ALIAS and ANDROID_KEY_PASSWORD repository secrets to sign '
    'the release APK.';
const String _openssl = '/opt/homebrew/opt/openssl@3/bin/openssl';
const String _publicKeyDefine =
    r'--dart-define=FIELD_NOTES_UPDATE_PUBLIC_KEY=${{ vars.UPDATE_PUBLIC_KEY }}';
const String _selfUpdate = '-P fieldNotesSelfUpdate=true';
const String _retryTool = 'tool/release/retry_through_download_outage.sh';
const String _retry = 'bash $_retryTool ';
const String _gradleServerFailure =
    'Exception in thread "main" java.io.IOException: Server returned HTTP '
    'response code: 504 for URL: https://github.com/gradle/gradle-distributions'
    '/releases/download/v9.1.0/gradle-9.1.0-all.zip';
const String _kotlinServerFailure =
    "> Could not GET 'https://github.com/JetBrains/kotlin/releases/download"
    "/v2.3.20/kotlin-compiler-embeddable-2.3.20.jar'. Received status code 504 "
    'from server: Gateway Time-out';
const String _compileFailure =
    'Compilation failed; see the compiler error output for details.';
const String _scriptedBuild = r'''#!/bin/bash
attempt=$(( $(cat attempts 2>/dev/null || echo 0) + 1 ))
echo "$attempt" > attempts
printf '%s\n' "$@" > arguments
if [[ ! -f "attempt-$attempt.status" ]]; then
  kill -TERM "$PPID"
  exit 1
fi
cat "attempt-$attempt.output" >&2
exit "$(cat "attempt-$attempt.status")"
''';
const String _recordedWait = r'''#!/bin/bash
echo "$1" >> waits
''';
const String _releaseBody = r'"$RUNNER_TEMP/release-body.md"';
const String _missingKeyError =
    '::error::Set the UPDATE_SIGNING_KEY secret and the UPDATE_PUBLIC_KEY '
    'variable to sign updates.';
const String _mismatchError =
    '::error::UPDATE_PUBLIC_KEY does not match UPDATE_SIGNING_KEY.';
const String _sampleChangelog =
    '# Changelog\n'
    '\n'
    '## [Unreleased]\n'
    '\n'
    '### New\n'
    '\n'
    '- Something still in the works.\n'
    '\n'
    '## [1.2.0] - 2026-10-12\n'
    '\n'
    'Updates now install from Settings.\n'
    '\n'
    '### New\n'
    '\n'
    '- An About page.\n'
    '\n'
    '## [1.1.0] - 2026-09-01\n'
    '\n'
    '### Fixed\n'
    '\n'
    '- A crash on launch.\n';
const String _sampleSection =
    'Updates now install from Settings.\n'
    '\n'
    '### New\n'
    '\n'
    '- An About page.';

String _workflow() => File('.github/workflows/release.yml').readAsStringSync();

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

String _script(String step) {
  final List<String> lines = step.split('\n');
  final int start = lines.indexWhere((String line) => line.trim() == 'run: |');
  expect(start, isNot(-1), reason: 'the step must run a block script');
  return lines
      .sublist(start + 1)
      .takeWhile((String line) => line.isEmpty || line.startsWith('          '))
      .map((String line) => line.isEmpty ? line : line.substring(10))
      .join('\n');
}

ProcessResult _bash(
  String script,
  Directory directory,
  Map<String, String> environment,
) {
  return Process.runSync(
    '/bin/bash',
    <String>['--noprofile', '--norc', '-eo', 'pipefail', '-c', script],
    workingDirectory: directory.path,
    environment: <String, String>{'PATH': '/usr/bin:/bin', ...environment},
    includeParentEnvironment: false,
  );
}

Directory _scratch() {
  final Directory directory = Directory.systemTemp.createTempSync(
    'release_workflow_test',
  );
  addTearDown(() => directory.deleteSync(recursive: true));
  return directory;
}

void _requireOpenssl() {
  if (!File(_openssl).existsSync()) {
    fail(
      'OpenSSL 3 is missing at $_openssl. The system openssl is LibreSSL and '
      'cannot sign with Ed25519; install OpenSSL 3 with brew install openssl@3.',
    );
  }
}

void _copyTool(String path, Directory directory) {
  final File target = File('${directory.path}/$path')
    ..parent.createSync(recursive: true);
  File(path).copySync(target.path);
}

String _generateKey(Directory directory, String name) {
  final String path = '${directory.path}/$name.pem';
  final ProcessResult result = Process.runSync(_openssl, <String>[
    'genpkey',
    '-algorithm',
    'ed25519',
    '-out',
    path,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return path;
}

String _publicKeyText(String pem) {
  final ProcessResult result = Process.runSync(_openssl, <String>[
    'pkey',
    '-in',
    pem,
    '-pubout',
    '-outform',
    'DER',
  ], stdoutEncoding: null);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  final List<int> der = result.stdout as List<int>;
  return base64.encode(der.sublist(der.length - updatePublicKeyBytes));
}

void _expectInOrder(String script, List<String> needles) {
  int from = 0;
  for (final String needle in needles) {
    final int at = script.indexOf(needle, from);
    expect(at, isNot(-1), reason: 'expected $needle after offset $from');
    from = at + needle.length;
  }
}

typedef _RetryRun = ({
  int exitCode,
  String output,
  int attempts,
  List<String> waits,
  List<String> arguments,
});

_RetryRun _runThroughRetry(List<(int, String)> outcomes) {
  final Directory directory = _scratch();
  _copyTool(_retryTool, directory);
  final Directory bin = Directory('${directory.path}/bin')..createSync();
  for (final (int index, (int status, String output)) in outcomes.indexed) {
    final String attempt = '${directory.path}/attempt-${index + 1}';
    File('$attempt.output').writeAsStringSync('$output\n');
    File('$attempt.status').writeAsStringSync('$status');
  }
  final File build = File('${bin.path}/scripted-build')
    ..writeAsStringSync(_scriptedBuild);
  final File wait = File('${bin.path}/sleep')..writeAsStringSync(_recordedWait);
  Process.runSync('chmod', <String>['+x', build.path, wait.path]);

  final ProcessResult result = _bash(
    '${_retry}scripted-build --release "two words"',
    directory,
    <String, String>{'PATH': '${bin.path}:/usr/bin:/bin'},
  );
  final File waits = File('${directory.path}/waits');
  return (
    exitCode: result.exitCode,
    output: result.stdout as String,
    attempts: int.parse(
      File('${directory.path}/attempts').readAsStringSync().trim(),
    ),
    waits: waits.existsSync() ? waits.readAsLinesSync() : <String>[],
    arguments: File('${directory.path}/arguments').readAsLinesSync(),
  );
}

void main() {
  test(
    'a version tag builds all three platforms and publishes one release',
    () {
      final String workflow = _workflow();

      expect(workflow, startsWith('name: release\n'));
      expect(workflow, contains("on:\n  push:\n    tags:\n      - 'v*'\n"));
      expect(workflow, contains('\npermissions:\n  contents: read\n'));

      const Map<String, String> runners = <String, String>{
        'macos': 'macos-latest',
        'windows': 'windows-latest',
        'android': 'ubuntu-latest',
      };
      for (final MapEntry<String, String> runner in runners.entries) {
        final String job = _job(workflow, runner.key);
        expect(job, contains('\n    runs-on: ${runner.value}\n'));
        expect(job, contains('- uses: actions/checkout@v7\n'));
        expect(
          job,
          contains(
            '- uses: subosito/flutter-action@v2\n'
            '        with:\n'
            "          flutter-version: '3.47.5'\n"
            '          channel: stable\n'
            '          cache: true\n',
          ),
        );
        expect(job, contains('run: flutter pub get\n'));
        expect(
          job,
          contains(
            'run: dart run build_runner build --delete-conflicting-outputs\n',
          ),
        );
        expect(job, isNot(contains('contents: write')));
        expect(job, isNot(contains('gh release')));
      }

      final String release = _job(workflow, 'release');
      expect(
        release,
        contains('\n    needs: [macos, windows, windows-arm, android]\n'),
      );
      expect(release, contains('\n    $_tagGuard\n'));
      expect(release, contains('\n    runs-on: ubuntu-latest\n'));
      expect(release, contains('\n    permissions:\n      contents: write\n'));
      expect(release, isNot(contains('always()')));
      expect(release, isNot(contains('cancelled()')));
      expect(release, isNot(contains('failure()')));

      final List<String> steps = _steps(release);
      final int checkout = _stepIndex(steps, 'uses: actions/checkout@v7');
      final int version = _stepIndex(
        steps,
        r'echo "VERSION=${GITHUB_REF_NAME#v}" >> "$GITHUB_ENV"',
      );
      final int download = _stepIndex(
        steps,
        'uses: actions/download-artifact@v8',
      );
      final int checksums = _stepIndex(steps, 'sha256sum');
      final int publish = _stepIndex(steps, 'gh release create');
      expect(checkout, 0);
      expect(version, greaterThan(checkout));
      expect(download, greaterThan(version));
      expect(checksums, greaterThan(download));
      expect(publish, greaterThan(checksums));

      expect(steps[version], contains('shell: bash'));
      expect(steps[download], contains('path: dist\n'));
      expect(steps[download], contains('merge-multiple: true'));
      expect(steps[download], isNot(contains('name:')));
      expect(steps[checksums], contains('working-directory: dist\n'));
      expect(
        steps[checksums],
        contains(
          r'sha256sum "field-notes-$VERSION-macos.dmg" '
          r'"field-notes-$VERSION-windows-x64-setup.exe" '
          r'"field-notes-$VERSION-windows-arm64-setup.exe" '
          r'"field-notes-$VERSION-android.apk" > SHA256SUMS.txt',
        ),
      );

      final String publishStep = steps[publish];
      expect(publishStep, contains(r'GH_TOKEN: ${{ github.token }}'));
      expect(
        publishStep,
        contains(
          r'gh release create "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" '
          r'--title "Field Notes $VERSION" '
          '--notes-file $_releaseBody',
        ),
      );
      for (final String asset in <String>[
        r'"dist/field-notes-$VERSION-macos.dmg"',
        r'"dist/field-notes-$VERSION-windows-x64-setup.exe"',
        r'"dist/field-notes-$VERSION-windows-arm64-setup.exe"',
        r'"dist/field-notes-$VERSION-android.apk"',
        'dist/SHA256SUMS.txt',
      ]) {
        expect(publishStep, contains(asset));
      }
      expect(publishStep, contains(r'if [[ "$VERSION" == *-* ]]; then'));
      expect(publishStep, contains('prerelease=(--prerelease)'));
      expect(publishStep, contains(r'"${prerelease[@]}"'));

      expect('gh release create'.allMatches(workflow), hasLength(1));
      expect(File('tool/release/release_notes.md').existsSync(), isTrue);
    },
  );

  test('every build job reads one version value', () {
    final String workflow = _workflow();
    final Set<String> versionSteps = <String>{};

    for (final MapEntry<String, String> target in _buildTargets.entries) {
      final String job = _job(workflow, target.key);
      final List<String> steps = _steps(job);
      final int version = _stepIndex(steps, '\n        id: version\n');
      final String step = steps[version];
      versionSteps.add(step);

      expect(step, contains('\n        shell: bash\n'));
      expect(step, contains(r'version="${GITHUB_REF_NAME#v}"'));
      expect(step, contains(r'version="${name}-pr${GITHUB_RUN_NUMBER}"'));
      expect(step, contains(r'echo "version=$version" >> "$GITHUB_OUTPUT"'));
      expect(
        step,
        contains(r'echo "build_name=${version%%-*}" >> "$GITHUB_OUTPUT"'),
      );

      for (int index = 0; index < steps.length; index++) {
        if (steps[index].contains('steps.version.outputs.version')) {
          expect(index, greaterThan(version));
        }
      }

      expect(
        RegExp(r'\$\{?VERSION\b').hasMatch(job),
        isFalse,
        reason: 'the ${target.key} job must not read \$VERSION',
      );
      expect(
        RegExp(r'\$env:VERSION\b', caseSensitive: false).hasMatch(job),
        isFalse,
        reason: 'the ${target.key} job must not read \$env:VERSION',
      );

      final List<String> builds = steps
          .where(
            (String candidate) =>
                candidate.contains('flutter build ${target.value} '),
          )
          .toList();
      expect(builds, hasLength(2));
      final String tagged = builds.singleWhere(
        (String candidate) => candidate.contains(_tagGuard),
      );
      final String buildName = target.key == 'macos'
          ? r'${{ steps.version.outputs.build_name }}'
          : _version;
      final String selfUpdate = target.key == 'android' ? ' $_selfUpdate' : '';
      final String retry = target.key == 'android' ? _retry : '';
      expect(
        tagged,
        endsWith(
          'run: ${retry}flutter build ${target.value} --release '
          '--build-name $buildName --build-number \${{ github.run_number }} '
          '$_publicKeyDefine$selfUpdate',
        ),
      );
      final String untagged = builds.singleWhere(
        (String candidate) => candidate.contains(_pullRequestGuard),
      );
      expect(
        untagged,
        endsWith('run: ${retry}flutter build ${target.value} --release'),
      );
    }

    expect(versionSteps, hasLength(1));

    final String macos = _job(workflow, 'macos');
    expect(macos, contains('"field-notes-$_version-macos.dmg"'));
    expect(macos, contains('path: field-notes-$_version-macos.dmg\n'));

    final String windows = _job(workflow, 'windows');
    expect(windows, contains('"/DAppVersion=$_version"'));
    expect(
      windows,
      contains('"/DOutputBaseName=field-notes-$_version-windows-x64-setup"'),
    );

    final String android = _job(workflow, 'android');
    expect(android, contains('"field-notes-$_version-android.apk"'));
    expect(android, contains('"field-notes-$_version-android.aab"'));
    expect(
      android,
      contains(
        'path: |\n'
        '            field-notes-$_version-android.apk\n'
        '            field-notes-$_version-android.aab\n',
      ),
    );

    final List<String> bundles = _steps(android)
        .where(
          (String candidate) => candidate.contains('flutter build appbundle'),
        )
        .toList();
    expect(bundles, hasLength(2));
    expect(
      bundles.singleWhere((String candidate) => candidate.contains(_tagGuard)),
      endsWith(
        'run: ${_retry}flutter build appbundle --release '
        '--build-name $_version --build-number \${{ github.run_number }} '
        '$_publicKeyDefine',
      ),
    );
    expect(
      bundles.singleWhere(
        (String candidate) => candidate.contains(_pullRequestGuard),
      ),
      endsWith('run: ${_retry}flutter build appbundle --release'),
    );
  });

  test('the version step names tag and pull-request builds', () {
    final String step = _steps(_job(_workflow(), 'macos')).singleWhere(
      (String candidate) => candidate.contains('\n        id: version\n'),
    );
    final String script = _script(step);
    final Directory directory = _scratch();
    File('pubspec.yaml').copySync('${directory.path}/pubspec.yaml');
    final String name = RegExp(
      r'^version:\s*([^+\s]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1)!;

    (int, String, String) run(String ref, String refName) {
      final File output = File('${directory.path}/output')
        ..writeAsStringSync('');
      final ProcessResult result = _bash(script, directory, <String, String>{
        'GITHUB_REF': ref,
        'GITHUB_REF_NAME': refName,
        'GITHUB_RUN_NUMBER': '42',
        'GITHUB_OUTPUT': output.path,
      });
      return (
        result.exitCode,
        result.stdout as String,
        output.readAsStringSync(),
      );
    }

    expect(run('refs/tags/v1.2.0', 'v1.2.0'), (
      0,
      '',
      'version=1.2.0\nbuild_name=1.2.0\n',
    ));
    expect(run('refs/tags/v1.2.0-beta.1', 'v1.2.0-beta.1'), (
      0,
      '',
      'version=1.2.0-beta.1\nbuild_name=1.2.0\n',
    ));
    expect(run('refs/pull/7/merge', '7/merge'), (
      0,
      '',
      'version=$name-pr42\nbuild_name=$name\n',
    ));
    expect(run('refs/heads/main', 'main'), (
      0,
      '',
      'version=$name-pr42\nbuild_name=$name\n',
    ));

    final (int code, String stdout, String written) = run(
      r'refs/tags/v1.2.0$(id)',
      r'v1.2.0$(id)',
    );
    expect(code, isNot(0));
    expect(stdout, startsWith('::error::'));
    expect(written, isEmpty);
  });

  test('pull requests build every platform without publishing', () {
    final String workflow = _workflow();
    final List<String> lines = workflow.split('\n');
    final int trigger = lines.indexOf('  pull_request:');
    expect(trigger, isNot(-1));
    expect(lines[trigger + 1], '    paths:');
    final List<String> paths = lines
        .sublist(trigger + 2)
        .takeWhile((String line) => line.startsWith('      - '))
        .map((String line) => line.trim())
        .toList();
    expect(paths, hasLength(12));
    expect(paths.toSet(), <String>{
      "- 'windows/**'",
      "- 'macos/**'",
      "- 'android/**'",
      "- 'lib/**'",
      "- 'pubspec.yaml'",
      "- 'pubspec.lock'",
      "- '.github/workflows/release.yml'",
      "- 'tool/release/**'",
      "- 'third_party/**'",
      "- 'packages/**'",
      "- 'shaders/**'",
      "- 'assets/**'",
    });
    expect(workflow, contains('\n  workflow_dispatch:\n'));
    expect(
      workflow,
      contains(
        '\nconcurrency:\n'
        r'  group: release-${{ github.ref }}'
        '\n'
        r"  cancel-in-progress: ${{ github.event_name == 'pull_request' }}"
        '\n',
      ),
    );

    for (final String name in _buildTargets.keys) {
      final String job = _job(workflow, name);
      final List<String> steps = _steps(job);
      final int upload = _stepIndex(steps, 'uses: actions/upload-artifact@v7');
      expect(upload, steps.length - 1);
      expect(steps[upload], contains('\n          name: $name\n'));
      expect(steps[upload], endsWith('if-no-files-found: error'));
      expect(steps[upload], isNot(contains('if:')));
      expect(job, isNot(contains('\n    if:')));
      expect(job, isNot(contains('permissions:')));
      expect(job, isNot(contains('gh release')));
      for (final String step in steps) {
        if (step.contains('secrets.')) {
          expect(step, contains('\n        $_tagGuard\n'));
        }
      }
    }
    expect(_job(workflow, 'windows'), contains('          path: dist/*.exe\n'));

    final String release = _job(workflow, 'release');
    expect(release, contains('\n    $_tagGuard\n'));
  });

  test('the Windows build carries the Visual C++ runtime', () {
    final String job = _job(_workflow(), 'windows');
    expect(job, contains('\n    defaults:\n      run:\n        shell: pwsh\n'));

    final List<String> steps = _steps(job);
    final int build = steps.lastIndexWhere(
      (String candidate) =>
          candidate.contains('flutter build windows --release'),
    );
    final int runtime = _stepIndex(steps, 'vcruntime140_1.dll');
    final int installer = _stepIndex(steps, 'run: iscc ');
    expect(build, isNot(-1));
    expect(runtime, greaterThan(build));
    expect(installer, greaterThan(runtime));

    final String step = steps[runtime];
    expect(
      step,
      contains(
        r'$release = Join-Path $env:GITHUB_WORKSPACE '
        r"'build\windows\x64\runner\Release'",
      ),
    );
    expect(
      step,
      contains(
        r"if (-not (Test-Path -LiteralPath (Join-Path $release 'field_notes.exe'))) {",
      ),
    );
    expect(
      step,
      contains(
        r"foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', "
        r"'vcruntime140_1.dll')) {",
      ),
    );
    expect(step, contains(r"$source = Join-Path 'C:\Windows\System32' $dll"));
    expect(step, contains(r'if (-not (Test-Path -LiteralPath $source)) {'));
    expect(
      step,
      contains(r'Copy-Item -LiteralPath $source -Destination $release -Force'),
    );
    expect('exit 1'.allMatches(step), hasLength(2));
    expect(step.indexOf('field_notes.exe'), lessThan(step.indexOf('foreach')));

    final String iscc = steps[installer];
    expect(
      iscc,
      contains(
        r'"/DSourceDir=$env:GITHUB_WORKSPACE\build\windows\x64\runner\Release"',
      ),
    );
    expect(iscc, contains(r'"/O$env:GITHUB_WORKSPACE\dist"'));
    expect(iscc, endsWith(r'tool\release\windows\field_notes.iss'));
  });

  test('a tag build refuses to ship without the signing secrets', () {
    final String workflow = _workflow();
    final List<String> steps = _steps(_job(workflow, 'android'));

    final String java = steps[_stepIndex(steps, 'uses: actions/setup-java@v6')];
    expect(java, contains('distribution: temurin\n'));
    expect(java, endsWith("java-version: '17'"));

    final int signing = _stepIndex(steps, 'android/key.properties');
    final int build = _stepIndex(steps, '--build-name');
    expect(signing, lessThan(build));

    final String step = steps[signing];
    expect(step, contains('\n        $_tagGuard\n'));
    expect(step, contains('\n        shell: bash\n'));
    for (final String secret in _signingSecrets) {
      expect(step, contains('$secret: \${{ secrets.$secret }}\n'));
      expect(step, contains('-z "\$$secret"'));
    }
    expect(step, contains('echo "$_signingError"\n'));
    expect(step, contains('exit 1'));
    expect(
      step,
      contains(
        r'''printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode > android/app/release.jks''',
      ),
    );
    expect(
      step,
      contains(r'''escape() { printf '%s' "$1" | sed 's/\\/\\\\/g'; }'''),
    );
    expect(
      step,
      contains(
        r'''printf 'storePassword=%s\n' "$(escape "$ANDROID_KEYSTORE_PASSWORD")"''',
      ),
    );
    expect(
      step,
      contains(
        r'''printf 'keyPassword=%s\n' "$(escape "$ANDROID_KEY_PASSWORD")"''',
      ),
    );
    expect(
      step,
      contains(r'''printf 'keyAlias=%s\n' "$(escape "$ANDROID_KEY_ALIAS")"'''),
    );
    expect(step, contains(r"printf 'storeFile=release.jks\n'"));
    expect(step, endsWith('} > android/key.properties'));

    expect('secrets.ANDROID_'.allMatches(workflow), hasLength(4));
    expect('secrets.'.allMatches(workflow), hasLength(6));
  });

  test(
    'the signing step writes key.properties only when every secret is set',
    () {
      final String gradle = File('android/app/build.gradle.kts')
          .readAsStringSync();
      expect(gradle, contains('rootProject.file("key.properties")'));
      expect(
        gradle,
        contains(
          'storeFile = file(keystoreProperties.getProperty("storeFile"))',
        ),
      );

      final String step = _steps(_job(_workflow(), 'android')).singleWhere(
        (String candidate) => candidate.contains('android/key.properties'),
      );
      final String script = _script(step);
      final Directory directory = _scratch();
      Directory('${directory.path}/android/app').createSync(recursive: true);
      final File properties = File('${directory.path}/android/key.properties');
      final File keystore = File('${directory.path}/android/app/release.jks');
      final Map<String, String> secrets = <String, String>{
        'ANDROID_KEYSTORE_BASE64': base64Encode(<int>[1, 2, 3, 250]),
        'ANDROID_KEYSTORE_PASSWORD': 'store-secret',
        'ANDROID_KEY_ALIAS': 'upload',
        'ANDROID_KEY_PASSWORD': 'key-secret',
      };

      for (final String missing in _signingSecrets) {
        final ProcessResult refused = _bash(script, directory, <String, String>{
          ...secrets,
          missing: '',
        });
        expect(refused.exitCode, 1, reason: 'an empty $missing must fail');
        expect(refused.stdout, '$_signingError\n');
        expect(properties.existsSync(), isFalse);
        expect(keystore.existsSync(), isFalse);
      }

      final ProcessResult signed = _bash(script, directory, secrets);
      expect(signed.exitCode, 0, reason: '${signed.stderr}');
      expect(keystore.readAsBytesSync(), <int>[1, 2, 3, 250]);
      expect(properties.readAsLinesSync(), <String>[
        'storePassword=store-secret',
        'keyPassword=key-secret',
        'keyAlias=upload',
        'storeFile=release.jks',
      ]);
    },
  );

  test('a version tag sends the app bundle to Google Play once switched on', () {
    final String workflow = _workflow();
    final String play = _job(workflow, 'play');

    expect(play, contains('\n    needs: [release]\n'));
    expect(
      play,
      contains(
        "\n    if: startsWith(github.ref, 'refs/tags/v') && "
        "vars.PLAY_UPLOAD == 'true'\n",
      ),
    );
    expect(play, contains('\n    runs-on: ubuntu-latest\n'));
    expect(play, contains('\n    environment: google-play\n'));
    expect(
      play,
      contains(
        '\n    concurrency:\n'
        '      group: play-upload\n'
        '      cancel-in-progress: false\n',
      ),
    );
    expect(play, isNot(contains('permissions:')));
    expect(play, isNot(contains('contents: write')));

    final List<String> steps = _steps(play);
    final int track = _stepIndex(steps, '\n        id: play\n');
    final int download = _stepIndex(
      steps,
      'uses: actions/download-artifact@v8',
    );
    final int upload = _stepIndex(
      steps,
      'uses: r0adkll/upload-google-play@'
      'e738b9dd8f2476ea806d921b64aacd24f34515a5\n',
    );
    expect(track, 0);
    expect(download, greaterThan(track));
    expect(upload, greaterThan(download));

    expect(steps[track], contains('\n        shell: bash\n'));
    expect(
      steps[track],
      contains(r'PLAY_RELEASE_TRACK: ${{ vars.PLAY_RELEASE_TRACK }}'),
    );
    expect(
      steps[track],
      contains(r'PLAY_RELEASE_STATUS: ${{ vars.PLAY_RELEASE_STATUS }}'),
    );
    expect(steps[track], isNot(contains(r'${{ vars.PLAY_RELEASE_TRACK }}"')));
    expect(steps[download], contains('\n          name: android\n'));
    expect(steps[download], endsWith('\n          path: dist'));

    final String send = steps[upload];
    for (final String input in <String>[
      r'serviceAccountJsonPlainText: ${{ secrets.PLAY_SERVICE_ACCOUNT_JSON }}',
      'packageName: dev.satanshumishra.field_notes',
      r'releaseFiles: dist/field-notes-${{ steps.play.outputs.version }}-android.aab',
      r'tracks: ${{ steps.play.outputs.track }}',
      r'status: ${{ steps.play.outputs.status }}',
      r'releaseName: ${{ steps.play.outputs.version }}',
    ]) {
      expect(send, contains('\n          $input'));
    }
    expect(
      'secrets.PLAY_SERVICE_ACCOUNT_JSON'.allMatches(workflow),
      hasLength(1),
    );

    final String script = _script(steps[track]);
    final Directory directory = _scratch();
    (int, String, String) run(
      String refName, {
      String track = '',
      String status = '',
    }) {
      final File output = File('${directory.path}/output')
        ..writeAsStringSync('');
      final ProcessResult result = _bash(script, directory, <String, String>{
        'GITHUB_REF_NAME': refName,
        'GITHUB_OUTPUT': output.path,
        'PLAY_RELEASE_TRACK': track,
        'PLAY_RELEASE_STATUS': status,
      });
      return (
        result.exitCode,
        result.stdout as String,
        output.readAsStringSync(),
      );
    }

    expect(run('v1.2.0-rc.1'), (
      0,
      '',
      'version=1.2.0-rc.1\ntrack=internal\nstatus=completed\n',
    ));
    expect(run('v1.2.0'), (
      0,
      '',
      'version=1.2.0\ntrack=alpha\nstatus=completed\n',
    ));
    expect(run('v1.2.0', track: 'production'), (
      0,
      '',
      'version=1.2.0\ntrack=production\nstatus=completed\n',
    ));
    expect(run('v1.2.0-rc.2', track: 'production'), (
      0,
      '',
      'version=1.2.0-rc.2\ntrack=internal\nstatus=completed\n',
    ));
    expect(run('v1.2.0', status: 'draft'), (
      0,
      '',
      'version=1.2.0\ntrack=alpha\nstatus=draft\n',
    ));

    for (final (String, String) bad in <(String, String)>[
      ('nightly', ''),
      ('production; echo hacked', ''),
      ('', 'inProgress'),
    ]) {
      final (int code, String stdout, String written) = run(
        'v1.2.0',
        track: bad.$1,
        status: bad.$2,
      );
      expect(code, isNot(0));
      expect(stdout, startsWith('::error::'));
      expect(written, isEmpty);
    }
  });

  test('the macOS job packs Field Notes.app into a disk image', () {
    final List<String> steps = _steps(_job(_workflow(), 'macos'));
    final int build = steps.lastIndexWhere(
      (String candidate) => candidate.contains('flutter build macos --release'),
    );
    final int pack = _stepIndex(steps, 'tool/release/macos/make_dmg.sh');
    final int upload = _stepIndex(steps, 'uses: actions/upload-artifact@v7');
    expect(build, isNot(-1));
    expect(pack, greaterThan(build));
    expect(upload, greaterThan(pack));
    expect(
      steps[pack],
      endsWith(
        'run: bash tool/release/macos/make_dmg.sh '
        '"build/macos/Build/Products/Release/Field Notes.app" '
        '"field-notes-$_version-macos.dmg"',
      ),
    );
    expect(
      File('macos/Runner/Configs/AppInfo.xcconfig').readAsStringSync(),
      contains('PRODUCT_NAME = Field Notes\n'),
    );

    final String script = File('tool/release/macos/make_dmg.sh')
        .readAsStringSync();
    expect(script, startsWith('#!/usr/bin/env bash\nset -euo pipefail\n'));
    expect(script, contains('app="\$1"\noutput="\$2"\n'));
    expect(script, contains(r'stage="$(mktemp -d)"'));
    expect(script, contains(r'''trap 'rm -rf "$stage"' EXIT'''));
    expect(script, contains(r'ditto "$app" "$stage/$(basename "$app")"'));
    expect(script, contains(r'ln -s /Applications "$stage/Applications"'));
    expect(
      script,
      contains(
        r'''hdiutil create -volname 'Field Notes' -srcfolder "$stage" -ov -format UDZO "$output"''',
      ),
    );
    expect(script, isNot(contains('codesign')));
  });

  test('a tag publishes signed update files and changelog notes', () async {
    final String workflow = _workflow();

    for (final (String job, String command) in <(String, String)>[
      ('macos', 'flutter build macos '),
      ('windows', 'flutter build windows '),
      ('windows-arm', 'flutter build windows '),
      ('android', 'flutter build apk '),
      ('android', 'flutter build appbundle '),
    ]) {
      final List<String> builds = _steps(_job(workflow, job))
          .where((String candidate) => candidate.contains(command))
          .toList();
      expect(builds, hasLength(2));
      final String tagged = builds.singleWhere(
        (String candidate) => candidate.contains(_tagGuard),
      );
      final String untagged = builds.singleWhere(
        (String candidate) => candidate.contains(_pullRequestGuard),
      );
      expect(tagged, contains(' $_publicKeyDefine'));
      expect(
        tagged.contains(_selfUpdate),
        command == 'flutter build apk ',
        reason: 'only the tagged APK build updates itself',
      );
      expect(untagged, isNot(contains('UPDATE_PUBLIC_KEY')));
      expect(untagged, isNot(contains('fieldNotesSelfUpdate')));
      expect(untagged, isNot(contains('env:')));
    }
    expect(_selfUpdate.allMatches(workflow), hasLength(1));
    expect('fieldNotesSelfUpdate'.allMatches(workflow), hasLength(1));
    expect(_publicKeyDefine.allMatches(workflow), hasLength(5));

    final String macosBuild = _steps(_job(workflow, 'macos')).singleWhere(
      (String candidate) =>
          candidate.contains('flutter build macos ') &&
          candidate.contains(_tagGuard),
    );
    expect(
      macosBuild,
      contains(
        '\n        env:\n'
        r'          FIELD_NOTES_UPDATE_PUBLIC_KEY: ${{ vars.UPDATE_PUBLIC_KEY }}'
        '\n        run: flutter build macos ',
      ),
    );
    expect('vars.UPDATE_PUBLIC_KEY'.allMatches(workflow), hasLength(7));

    final List<String> steps = _steps(_job(workflow, 'release'));
    final int version = _stepIndex(
      steps,
      r'echo "VERSION=${GITHUB_REF_NAME#v}" >> "$GITHUB_ENV"',
    );
    final int notes = _stepIndex(steps, 'tool/release/changelog_section.sh');
    final int checksums = _stepIndex(steps, 'sha256sum');
    final int signing = _stepIndex(steps, 'tool/release/sign_update.sh');
    final int publish = _stepIndex(steps, 'gh release create');
    expect(notes, greaterThan(version));
    expect(signing, greaterThan(checksums));
    expect(publish, greaterThan(notes));
    expect(publish, greaterThan(signing));
    expect(publish, steps.length - 1);

    final String notesStep = steps[notes];
    expect(notesStep, contains('\n        shell: bash\n'));
    expect(notesStep, isNot(contains('if:')));
    expect(notesStep, isNot(contains('secrets.')));
    final String notesScript = _script(notesStep);
    expect(notesScript, isNot(contains(r'${{')));
    expect(notesScript, contains('> $_releaseBody'));

    final String signStep = steps[signing];
    expect(signStep, contains('\n        shell: bash\n'));
    expect(signStep, isNot(contains('if:')));
    expect(
      signStep,
      contains(
        '\n        env:\n'
        r'          UPDATE_SIGNING_KEY: ${{ secrets.UPDATE_SIGNING_KEY }}'
        '\n'
        r'          UPDATE_PUBLIC_KEY: ${{ vars.UPDATE_PUBLIC_KEY }}'
        '\n        run: |\n',
      ),
    );
    expect('secrets.UPDATE_SIGNING_KEY'.allMatches(workflow), hasLength(1));
    expect(
      workflow.replaceFirst(signStep, ''),
      isNot(contains('UPDATE_SIGNING_KEY')),
    );
    final String signScript = _script(signStep);
    expect(signScript, isNot(contains(r'${{')));
    expect(signScript, isNot(contains('*-*')));
    _expectInOrder(signScript, <String>[
      r'if [[ -z "$UPDATE_SIGNING_KEY" || -z "$UPDATE_PUBLIC_KEY" ]]; then',
      'echo "$_missingKeyError"\n',
      'exit 1\n',
      'umask 077\n',
      r'key="$(mktemp "$RUNNER_TEMP/',
      r'''trap 'rm -f "$key"' EXIT''',
      r'''printf '%s\n' "$UPDATE_SIGNING_KEY" > "$key"''',
      r'openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | base64',
      r'if [[ "$public" != "$UPDATE_PUBLIC_KEY" ]]; then',
      'echo "$_mismatchError"\n',
      'exit 1\n',
      r'bash tool/release/sign_update.sh "$key" dist/SHA256SUMS.txt '
          '> dist/SHA256SUMS.txt.sig',
      r'bash tool/release/sign_update.sh "$key" "dist/$dmg"',
      r'bash tool/release/macos/make_appcast.sh "$VERSION" '
          r'"$GITHUB_RUN_NUMBER" "dist/$dmg" '
          r'"https://github.com/$GITHUB_REPOSITORY/releases/download/'
          r'$GITHUB_REF_NAME/$dmg"',
      '> dist/appcast.xml',
    ]);

    final String publishStep = steps[publish];
    expect(publishStep, contains('--notes-file $_releaseBody '));
    expect(publishStep, isNot(contains('release_notes.md')));
    expect(
      RegExp(r'^ {12}("?dist/\S+?)(?: \\)?$', multiLine: true)
          .allMatches(publishStep)
          .map((RegExpMatch match) => match.group(1))
          .toList(),
      <String>[
        r'"dist/field-notes-$VERSION-macos.dmg"',
        r'"dist/field-notes-$VERSION-windows-x64-setup.exe"',
        r'"dist/field-notes-$VERSION-windows-arm64-setup.exe"',
        r'"dist/field-notes-$VERSION-android.apk"',
        'dist/SHA256SUMS.txt',
        'dist/SHA256SUMS.txt.sig',
        'dist/appcast.xml',
      ],
    );

    final Directory notesRoot = _scratch();
    _copyTool('tool/release/changelog_section.sh', notesRoot);
    _copyTool('tool/release/release_notes.md', notesRoot);
    File('${notesRoot.path}/CHANGELOG.md').writeAsStringSync(_sampleChangelog);
    final Directory notesTemp = Directory('${notesRoot.path}/runner-temp')
      ..createSync();
    final File body = File('${notesTemp.path}/release-body.md');
    final String installNotes = File('tool/release/release_notes.md')
        .readAsStringSync();
    (int, String, String?) compose(String version) {
      if (body.existsSync()) {
        body.deleteSync();
      }
      final ProcessResult result = _bash(
        notesScript,
        notesRoot,
        <String, String>{'VERSION': version, 'RUNNER_TEMP': notesTemp.path},
      );
      return (
        result.exitCode,
        result.stderr as String,
        body.existsSync() ? body.readAsStringSync() : null,
      );
    }

    expect(compose('1.2.0'), (0, '', '$_sampleSection\n\n$installNotes'));
    expect(compose('1.2.0-rc.1'), (0, '', '$_sampleSection\n\n$installNotes'));
    expect(compose('1.3.0-rc.1'), (0, '', installNotes));
    expect(compose('1.3.0'), (
      1,
      '::error::CHANGELOG.md has no section for 1.3.0.\n',
      null,
    ));

    _requireOpenssl();
    final Directory signRoot = _scratch();
    _copyTool('tool/release/sign_update.sh', signRoot);
    _copyTool('tool/release/macos/make_appcast.sh', signRoot);
    Directory('${signRoot.path}/bin').createSync();
    Link('${signRoot.path}/bin/openssl').createSync(_openssl);
    final Directory keys = Directory('${signRoot.path}/keys')..createSync();
    final String key = _generateKey(keys, 'update');
    final String otherKey = _generateKey(keys, 'other');
    final String secret = File(key).readAsStringSync().trimRight();
    final String publicKey = _publicKeyText(key);

    final Directory dist = Directory('${signRoot.path}/dist')..createSync();
    final List<int> dmgBytes = List<int>.generate(
      5000,
      (int index) => (index * 13 + 7) % 256,
    );
    final File dmg = File('${dist.path}/field-notes-1.2.0-macos.dmg')
      ..writeAsBytesSync(dmgBytes);
    final File sums = File('${dist.path}/SHA256SUMS.txt')
      ..writeAsStringSync(
        '${sha256.convert(dmgBytes)}  field-notes-1.2.0-macos.dmg\n',
      );
    final File signature = File('${dist.path}/SHA256SUMS.txt.sig');
    final File appcast = File('${dist.path}/appcast.xml');
    final Directory signTemp = Directory('${signRoot.path}/runner-temp')
      ..createSync();

    ProcessResult sign(String signingKey, String publicKeyText) {
      return _bash(signScript, signRoot, <String, String>{
        'PATH': '${signRoot.path}/bin:/usr/bin:/bin',
        'UPDATE_SIGNING_KEY': signingKey,
        'UPDATE_PUBLIC_KEY': publicKeyText,
        'VERSION': '1.2.0',
        'GITHUB_REF_NAME': 'v1.2.0',
        'GITHUB_REPOSITORY': 'SatanshuMishra/field-notes',
        'GITHUB_RUN_NUMBER': '42',
        'RUNNER_TEMP': signTemp.path,
      });
    }

    for (final (String, String, String) refused in <(String, String, String)>[
      ('', publicKey, _missingKeyError),
      (secret, '', _missingKeyError),
      (secret, _publicKeyText(otherKey), _mismatchError),
      ('not a private key', publicKey, _mismatchError),
    ]) {
      final ProcessResult result = sign(refused.$1, refused.$2);
      expect(result.exitCode, 1, reason: refused.$3);
      expect(result.stdout, '${refused.$3}\n');
      expect(signature.existsSync(), isFalse);
      expect(appcast.existsSync(), isFalse);
      expect(signTemp.listSync(), isEmpty, reason: 'the key file must go');
    }

    final ProcessResult signed = sign(secret, publicKey);
    expect(signed.exitCode, 0, reason: '${signed.stderr}');
    expect(signTemp.listSync(), isEmpty, reason: 'the key file must go');

    final ReleaseVerifier verifier = ReleaseVerifier.fromBase64(publicKey)!;
    final String sumsSignature = signature.readAsStringSync();
    expect(
      verifier.sumsAreSigned(sums.readAsBytesSync(), sumsSignature),
      isTrue,
    );
    expect(
      await verifier.verify(
        sums: sums.readAsBytesSync(),
        signature: sumsSignature,
        fileName: 'field-notes-1.2.0-macos.dmg',
        file: dmg,
      ),
      isTrue,
    );

    final String feed = appcast.readAsStringSync();
    expect(feed, contains('<sparkle:version>42</sparkle:version>'));
    expect(
      feed,
      contains(
        '<sparkle:shortVersionString>1.2.0</sparkle:shortVersionString>',
      ),
    );
    final RegExpMatch? enclosure = RegExp(
      r'<enclosure url="([^"]+)" length="(\d+)" '
      r'type="application/octet-stream" sparkle:edSignature="([^"]+)"/>',
    ).firstMatch(feed);
    expect(enclosure, isNotNull, reason: feed);
    expect(
      enclosure!.group(1),
      'https://github.com/SatanshuMishra/field-notes/releases/download/'
      'v1.2.0/field-notes-1.2.0-macos.dmg',
    );
    expect(enclosure.group(2), '5000');
    expect(verifier.sumsAreSigned(dmgBytes, enclosure.group(3)!), isTrue);
  });

  test('an Android build waits out server failures until it finishes', () {
    final _RetryRun run = _runThroughRetry(<(int, String)>[
      (1, _gradleServerFailure),
      (1, _kotlinServerFailure),
      (0, 'Built app-release.apk'),
    ]);

    expect(run.exitCode, 0);
    expect(run.attempts, 3);
    expect(run.waits, <String>['60', '60']);
    expect(run.output, contains(_gradleServerFailure));
    expect(run.output, contains(_kotlinServerFailure));
    expect(run.output, contains('Built app-release.apk'));
    expect('::warning::'.allMatches(run.output), hasLength(2));
  });

  test('a build that succeeds runs once and keeps its arguments', () {
    final _RetryRun run = _runThroughRetry(<(int, String)>[
      (0, '$_kotlinServerFailure\nBuilt app-release.apk'),
    ]);

    expect(run.exitCode, 0);
    expect(run.attempts, 1);
    expect(run.waits, isEmpty);
    expect(run.arguments, <String>['--release', 'two words']);
  });

  test('a build that fails for any other reason stops with its own status', () {
    for (final (int status, String output) in <(int, String)>[
      (3, _compileFailure),
      (
        1,
        "> Could not GET 'https://repo.maven.apache.org/a.jar'. "
            'Received status code 404 from server: Not Found',
      ),
      (
        1,
        'Server returned HTTP response code: 403 for URL: '
            'https://services.gradle.org/a.zip',
      ),
    ]) {
      final _RetryRun run = _runThroughRetry(<(int, String)>[(status, output)]);

      expect(run.exitCode, status, reason: output);
      expect(run.attempts, 1, reason: output);
      expect(run.waits, isEmpty, reason: output);
    }
  });

  test('a real failure after a server failure stops the build', () {
    final _RetryRun run = _runThroughRetry(<(int, String)>[
      (1, _gradleServerFailure),
      (7, _compileFailure),
    ]);

    expect(run.exitCode, 7);
    expect(run.attempts, 2);
    expect(run.waits, <String>['60']);
  });
}
