import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _environmentBlock(String pubspec) {
  final RegExpMatch? match = RegExp(
    r'^environment:\n((?:[ \t]+.*\n?)+)',
    multiLine: true,
  ).firstMatch(pubspec);
  expect(match, isNotNull, reason: 'pubspec.yaml must declare environment:');
  return match!.group(1)!;
}

String _dependenciesBlock(String pubspec) {
  final RegExpMatch? match = RegExp(
    r'^dependencies:\n((?:(?:[ \t]+.*)?\n)+?)(?=^\S)',
    multiLine: true,
  ).firstMatch(pubspec);
  expect(match, isNotNull, reason: 'pubspec.yaml must declare dependencies:');
  return match!.group(1)!;
}

Map<String, String> _jobs(String workflow) {
  final String body = workflow.substring(workflow.indexOf('\njobs:\n') + 7);
  final List<RegExpMatch> headers = RegExp(
    r'^  ([\w-]+):$',
    multiLine: true,
  ).allMatches(body).toList();
  return <String, String>{
    for (int index = 0; index < headers.length; index++)
      headers[index].group(1)!: body.substring(
        headers[index].end,
        index + 1 < headers.length ? headers[index + 1].start : body.length,
      ),
  };
}

const String _oldFlutter = '3.47.5';
const String _pin = "flutter-version: '3.50.4'";

void main() {
  group('toolchain pin', () {
    test('the project requires Flutter 3.50.4 and Dart 3.14.4', () {
      final String environment = _environmentBlock(
        File('pubspec.yaml').readAsStringSync(),
      );
      final String readme = File('README.md').readAsStringSync();

      expect(environment, contains('sdk: ^3.14.4'));
      expect(environment, contains("flutter: '>=3.50.4'"));
      expect(readme, contains('Install Flutter 3.50.4 or newer'));
      expect(readme, isNot(contains(_oldFlutter)));
    });

    test('CI builds the goldens and every release job with Flutter 3.50.4', () {
      final String goldens = File('.github/workflows/goldens.yml')
          .readAsStringSync();
      final String release = File('.github/workflows/release.yml')
          .readAsStringSync();
      final Map<String, String> builds = <String, String>{
        for (final MapEntry<String, String> job in _jobs(release).entries)
          if (job.value.contains('subosito/flutter-action')) job.key: job.value,
      };

      expect(_pin.allMatches(goldens), hasLength(1));
      expect(_pin.allMatches(release), hasLength(4));
      expect(builds, hasLength(4));
      for (final MapEntry<String, String> build in builds.entries) {
        expect(
          _pin.allMatches(build.value),
          hasLength(1),
          reason: 'the ${build.key} job must pin Flutter 3.50.4',
        );
      }
      expect(goldens, isNot(contains(_oldFlutter)));
      expect(release, isNot(contains(_oldFlutter)));
    });

    test('the Android build uses Gradle 9.5.0, the Android Gradle Plugin 9.3.1 and Kotlin 2.4.20', () {
      final String settings = File('android/settings.gradle.kts')
          .readAsStringSync();
      final String wrapper = File(
        'android/gradle/wrapper/gradle-wrapper.properties',
      ).readAsStringSync();
      final RegExpMatch? distribution = RegExp(
        r'^distributionUrl=(.*)$',
        multiLine: true,
      ).firstMatch(wrapper);

      expect(
        settings,
        contains('id("com.android.application") version "9.3.1"'),
      );
      expect(
        settings,
        contains('id("org.jetbrains.kotlin.android") version "2.4.20"'),
      );
      expect(distribution, isNotNull);
      expect(distribution!.group(1)!.trim(), endsWith('gradle-9.5.0-all.zip'));
    });

    test('no source imports the bundled Material or Cupertino library', () {
      final List<String> bundled = <String>[
        ['package:flutter', 'material.dart'].join('/'),
        ['package:flutter', 'cupertino.dart'].join('/'),
      ];
      final List<File> sources = <String>['lib', 'test', 'integration_test']
          .expand(
            (String root) =>
                Directory(root)
                    .listSync(recursive: true)
                    .whereType<File>()
                    .where((File file) => file.path.endsWith('.dart')),
          )
          .toList();
      final List<String> offenders = <String>[
        for (final File source in sources)
          if (bundled.any(source.readAsStringSync().contains)) source.path,
      ]..sort();
      final String dependencies = _dependenciesBlock(
        File('pubspec.yaml').readAsStringSync(),
      );

      expect(sources, isNotEmpty);
      expect(offenders, isEmpty);
      expect(
        dependencies,
        contains(RegExp(r'^  material_ui:', multiLine: true)),
      );
      expect(
        dependencies,
        contains(RegExp(r'^  cupertino_ui:', multiLine: true)),
      );
    });
  });
}
