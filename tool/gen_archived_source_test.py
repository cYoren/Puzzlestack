#!/usr/bin/env python3
"""Generate test-only imports for every archived game's Dart libraries.

Run after changing the catalog or an archived game's source files. The test
checks the generated imports against the catalog and filesystem, so forgetting
to rerun this script fails the test suite.
"""

from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
PROFILES = ROOT / "lib/data/game_profiles.dart"
GAMES = ROOT / "lib/ui/features/games"
OUTPUT = ROOT / "test/content/archived_source_compile_test.dart"


def main() -> None:
    ids = re.findall(
        r"^  '([^']+)': GameProfile\(tier: GameTier\.archive,",
        PROFILES.read_text(),
        re.MULTILINE,
    )
    assert ids, "No archived profiles found"
    # The standalone Dart guard cannot import Flutter's GameMetadata.
    (ROOT / 'tool/archived_ids.dart').write_text(
        '// GENERATED FILE -- run python3 tool/gen_archived_source_test.py.\n'
        'const archivedGameIds = <String>{\n'
        + ''.join(f"  '{game_id}',\n" for game_id in sorted(ids))
        + '};\n'
    )
    imports = []
    for game_id in ids:
        folder = GAMES / game_id
        assert folder.is_dir(), f"Missing archived game folder: {game_id}"
        for source in sorted(folder.rglob("*.dart")):
            if re.search(r"^part of\b", source.read_text(), re.MULTILINE):
                continue  # Its owning library imports the part.
            imports.append(source.relative_to(ROOT / "lib").as_posix())
    imports.sort()
    lines = [
        "// GENERATED FILE -- run python3 tool/gen_archived_source_test.py.",
        "// ignore_for_file: unused_import",
        "",
        "import 'dart:io';",
        "",
        "import 'package:flutter_test/flutter_test.dart';",
        "import 'package:puzzle/data/game_profiles.dart';",
    ]
    lines += [f"import 'package:puzzle/{path}';" for path in imports]
    lines += [
        "",
        "void main() {",
        "  test('every archived source library is imported by this test', () {",
        "    final folders = Directory('lib/ui/features/games')",
        "        .listSync()",
        "        .whereType<Directory>()",
        "        .map((directory) => directory.uri.pathSegments",
        "            .where((segment) => segment.isNotEmpty).last)",
        "        .toSet();",
        "    expect(folders, containsAll(archivedIds));",
        "    final expected = <String>{};",
        "    for (final id in archivedIds) {",
        "      for (final entity in Directory('lib/ui/features/games/$id')",
        "          .listSync(recursive: true)) {",
        "        if (entity is! File || !entity.path.endsWith('.dart')) continue;",
        "        final path = entity.path.replaceFirst('lib/', '');",
        "        final source = entity.readAsStringSync();",
        "        if (RegExp(r'^part of\\b', multiLine: true).hasMatch(source)) {",
        "          final owner = RegExp(r\"part of '([^']+)'\")",
        "              .firstMatch(source)?.group(1);",
        "          expect(owner, isNotNull, reason: path);",
        "          final parent = File('${entity.parent.path}/$owner');",
        "          expect(parent.existsSync(), isTrue, reason: path);",
        "          expect(parent.readAsStringSync(),",
        "              contains(\"part '${entity.uri.pathSegments.last}'\"),",
        "              reason: path);",
        "        } else {",
        "          expected.add(path);",
        "        }",
        "      }",
        "    }",
        "    final generated = File('test/content/archived_source_compile_test.dart')",
        "        .readAsLinesSync()",
        "        .map((line) => RegExp(",
        "              r\"^import 'package:puzzle/(ui/features/games/[^']+)';$\",",
        "            ).firstMatch(line)?.group(1))",
        "        .whereType<String>()",
        "        .toSet();",
        "    expect(generated, expected,",
        "        reason: 'run python3 tool/gen_archived_source_test.py');",
        "  });",
        "}",
    ]
    OUTPUT.write_text("\n".join(lines) + "\n")
    print(f"Generated {len(imports)} archived library imports for {len(ids)} games")


if __name__ == "__main__":
    main()
