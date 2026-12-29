import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('every workflow action is pinned to a full commit SHA', () {
    final List<File> workflows = Directory('.github/workflows')
        .listSync()
        .whereType<File>()
        .where((File f) => f.path.endsWith('.yml'))
        .toList();
    expect(workflows, isNotEmpty);
    final RegExp uses = RegExp(r'uses:\s*([^\s#]+)');
    final RegExp pinned = RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+@[0-9a-f]{40}$');
    for (final File file in workflows) {
      final String text = file.readAsStringSync();
      for (final RegExpMatch match in uses.allMatches(text)) {
        final String action = match.group(1)!;
        expect(
          pinned.hasMatch(action),
          isTrue,
          reason: '${file.path} uses unpinned action $action',
        );
      }
    }
  });

  test('the release workflow checks version, tests and signing before release',
      () {
    final String workflow = _read('.github/workflows/build.yml');
    expect(workflow, contains('workflow_dispatch:'));
    expect(workflow, isNot(contains('push:')));
    expect(workflow, isNot(contains("default: 'v1.0.0'")));
    expect(workflow, contains('Check version matches pubspec'));
    expect(workflow, contains('pubspec.yaml'));
    expect(workflow, contains('inputs.version'));
    expect(workflow, contains('Check tests exist'));
    expect(workflow, contains('flutter analyze'));
    expect(workflow, contains('flutter test -j 4'));
    expect(workflow, contains('Release signing secret'));
    expect(workflow, contains('Verify release APK is not debug signed'));

    final int versionAt = workflow.indexOf('Check version matches pubspec');
    final int testsAt = workflow.indexOf('flutter test -j 4');
    final int signingAt = workflow.indexOf('Verify release signing secrets');
    final int buildAt = workflow.indexOf('Build Android Artifacts');
    final int releaseAt = workflow.indexOf('Create Release');
    expect(versionAt, greaterThanOrEqualTo(0));
    expect(testsAt, greaterThan(versionAt));
    expect(signingAt, greaterThan(testsAt));
    expect(buildAt, greaterThan(signingAt));
    expect(releaseAt, greaterThan(buildAt));
  });

  test('the manual test workflow runs tests without secrets or a release', () {
    final String workflow = _read('.github/workflows/test.yml');
    expect(workflow, contains('workflow_dispatch:'));
    expect(workflow, contains('flutter analyze'));
    expect(workflow, contains('flutter test -j 4'));
    expect(workflow, isNot(contains('secrets.')));
    expect(workflow, isNot(contains('KEYSTORE')));
    expect(workflow, isNot(contains('flutter build')));
    expect(workflow, isNot(contains('Create Release')));
  });

  test('a release build cannot fall back to debug signing', () {
    final String gradle = _read('android/app/build.gradle.kts');
    expect(gradle, contains('signingConfig = signingConfigs.getByName("release")'));
    expect(gradle, isNot(contains('getByName("debug")')));
  });

  test('the version check reads the version from pubspec.yaml', () {
    final String pubspec = _read('pubspec.yaml');
    final RegExpMatch? match = RegExp(
      r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull);
    final String expected = 'v${match!.group(1)}';
    expect(expected, matches(RegExp(r'^v[0-9]+\.[0-9]+\.[0-9]+$')));
    final String workflow = _read('.github/workflows/build.yml');
    expect(workflow, contains('expected="v\${pubspec_version}"'));
  });
}
