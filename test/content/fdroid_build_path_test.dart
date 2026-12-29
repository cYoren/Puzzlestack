import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The Play Store build keeps its store plugins; the F-Droid build removes them
/// with `fdroid/prepare.py`. Keep the plugin imports confined to the two
/// wrapper files so the F-Droid stubs are the only thing that has to change.
void main() {
  test('store build still lists the store-only plugins', () {
    final String pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('  in_app_review:'));
    expect(pubspec, contains('  in_app_purchase:'));
    expect(pubspec, contains('  shorebird_code_push:'));
  });

  test('store plugin imports live only in their wrapper files', () {
    const Map<String, String> allowed = {
      'lib/core/store_review.dart': 'package:in_app_review/',
      'lib/data/purchase/in_app_purchase_gateway.dart':
          'package:in_app_purchase/',
    };
    final List<String> violations = <String>[];
    for (final FileSystemEntity entity
        in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final String path = entity.path.replaceAll('\\', '/');
      final String source = entity.readAsStringSync();
      for (final MapEntry<String, String> entry in allowed.entries) {
        if (path != entry.key && source.contains(entry.value)) {
          violations.add('$path imports ${entry.value}');
        }
      }
      if (path != 'lib/data/purchase/in_app_purchase_gateway.dart' &&
          source.contains('package:in_app_purchase_')) {
        violations.add('$path imports a platform purchase package');
      }
      if (source.contains('package:shorebird_code_push')) {
        violations.add('$path imports shorebird_code_push');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('F-Droid stubs exist and do not import a store plugin', () {
    for (final String path in <String>[
      'fdroid/lib/core/store_review.dart',
      'fdroid/lib/data/purchase/in_app_purchase_gateway.dart',
    ]) {
      final File file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path is missing');
      final String source = file.readAsStringSync();
      expect(source.contains('package:in_app_'), isFalse, reason: path);
      expect(source.contains('package:shorebird'), isFalse, reason: path);
    }
  });

  test('F-Droid metadata points at the current version and license', () {
    final String metadata =
        File('android/fdroid/com.medhub.puzzlestack.yml').readAsStringSync();
    expect(metadata, contains("versionName: '1.1.1'"));
    expect(metadata, contains('License: GPL-3.0-or-later'));
    expect(metadata, contains('Donate: https://ko-fi.com/gustvmar'));
    expect(metadata, contains('python3 -B fdroid/prepare.py'));
  });
}
