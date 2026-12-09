import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/static_guardrails.dart';

void main() {
  final libDirectory = Directory('lib');

  test('import boundaries have no new or stale exceptions', () {
    expect(findImportBoundaryViolations(libDirectory), isEmpty);
  });

  test('reachable lib source has no dead files', () {
    expect(findDeadFiles(libDirectory), isEmpty);
  });

  test('scanner handles directives, conditional exports and dead cycles', () {
    final root = Directory.systemTemp.createTempSync('guardrails_test_');
    addTearDown(() => root.deleteSync(recursive: true));
    void write(String path, String contents) {
      final file = File('${root.path}/$path');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(contents);
    }

    write('main.dart',
        "export 'core/entry.dart' if (dart.library.io) 'core/io.dart';");
    write(
        'core/entry.dart', "import 'package:puzzle/ui/features/feature.dart';");
    write('core/io.dart', '// import "unused.dart";');
    write('ui/features/feature.dart', '');
    write('unused_a.dart', "import 'unused_b.dart';");
    write('unused_b.dart', "import 'unused_a.dart';");

    final violations = findImportBoundaryViolations(root, exceptions: {});
    expect(violations.map((violation) => violation.target),
        ['ui/features/feature.dart']);
    expect(findDeadFiles(root), ['unused_a.dart', 'unused_b.dart']);
  });
}
