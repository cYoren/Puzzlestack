import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle/data/game_profiles.dart';

import '../../tool/archived_ids.dart';
import '../../tool/static_guardrails.dart';

void main() {
  final libDirectory = Directory('lib');

  test('standalone archive guard matches the catalog', () {
    expect(
      archivedGameIds,
      unorderedEquals(archivedIds),
      reason: 'Run python3 tool/gen_archived_source_test.py',
    );
  });

  test('import boundaries have no new or stale exceptions', () {
    expect(findImportBoundaryViolations(libDirectory), isEmpty);
  });

  test('reachable lib source has no dead files', () {
    expect(findDeadFiles(libDirectory), isEmpty);
    expect(findReachableArchivedFiles(libDirectory), isEmpty);
  });

  test('scanner handles directives, conditional exports and dead cycles', () {
    final root = Directory.systemTemp.createTempSync('guardrails_test_');
    addTearDown(() => root.deleteSync(recursive: true));
    void write(String path, String contents) {
      final file = File('${root.path}/$path');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(contents);
    }

    write(
      'main.dart',
      "export 'core/entry.dart' if (dart.library.io) 'core/io.dart';",
    );
    write(
      'core/entry.dart',
      "import 'package:puzzle/ui/features/feature.dart';",
    );
    write('core/io.dart', '// import "unused.dart";');
    write('ui/features/feature.dart', '');
    write('unused_a.dart', "import 'unused_b.dart';");
    write('unused_b.dart', "import 'unused_a.dart';");

    final violations = findImportBoundaryViolations(root, exceptions: {});
    expect(violations.map((violation) => violation.target), [
      'ui/features/feature.dart',
    ]);
    expect(findDeadFiles(root), ['unused_a.dart', 'unused_b.dart']);
  });

  test(
    'only catalog-archived game folders are exempt from dead-code checks',
    () {
      final root = Directory.systemTemp.createTempSync(
        'guardrails_archive_test_',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      void write(String path) {
        final file = File('${root.path}/$path');
        file.parent.createSync(recursive: true);
        file.writeAsStringSync('');
      }

      write('main.dart');
      write('ui/features/games/n_back/n_back_screen.dart');
      write('ui/features/games/sudoku/sudoku_screen.dart');
      write('ui/features/games/unknown/unknown_screen.dart');
      write('ui/core/orphan.dart');

      expect(findDeadFiles(root), [
        'ui/core/orphan.dart',
        'ui/features/games/sudoku/sudoku_screen.dart',
        'ui/features/games/unknown/unknown_screen.dart',
      ]);
    },
  );

  test('an indirect import of archived source fails the release guard', () {
    final root = Directory.systemTemp.createTempSync(
      'guardrails_reachable_archive_',
    );
    addTearDown(() => root.deleteSync(recursive: true));
    void write(String path, String contents) {
      final file = File('${root.path}/$path');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(contents);
    }

    write('main.dart', "import 'data/bridge.dart';");
    write(
      'data/bridge.dart',
      "import '../ui/features/games/n_back/n_back_screen.dart';",
    );
    write('ui/features/games/n_back/n_back_screen.dart', '');
    write('ui/features/games/corsi_blocks/corsi_blocks_screen.dart', '');

    expect(findDeadFiles(root), isEmpty);
    expect(findReachableArchivedFiles(root), [
      'ui/features/games/n_back/n_back_screen.dart',
    ]);
  });
}
