#!/usr/bin/env python3
"""Turn a Puzzlestack checkout into the F-Droid build variant.

The F-Droid build must not ship the store-only plugins. A Flutter flavor does
not drop Gradle or pub dependencies, so the F-Droid metadata runs this before
`flutter pub get`: it strips the proprietary plugin entries from pubspec.yaml
and replaces the store-backed wrappers with the no-op stubs under fdroid/.
"""

from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parent.parent

PLUGIN_DEPENDENCIES = (
    'in_app_review',
    'in_app_purchase',
    'in_app_purchase_android',
    'in_app_purchase_storekit',
    'shorebird_code_push',
)

STORE_ONLY_TESTS = (
    'test/data/plus_gateway_test.dart',
    'test/content/fdroid_build_path_test.dart',
)

STUBS = {
    'fdroid/lib/core/store_review.dart': 'lib/core/store_review.dart',
    'fdroid/lib/data/purchase/in_app_purchase_gateway.dart':
        'lib/data/purchase/in_app_purchase_gateway.dart',
}


def main() -> None:
    pubspec = ROOT / 'pubspec.yaml'
    text = pubspec.read_text()

    for name in PLUGIN_DEPENDENCIES:
        text, count = re.subn(rf'(?m)^  {re.escape(name)}:.*\n', '', text)
        if count != 1:
            raise SystemExit(
                f'{name}: expected one dependency line in pubspec.yaml, '
                f'found {count}'
            )

    # The Shorebird comment block is meaningless without its dependency.
    text, count = re.subn(
        r'(?m)^  # Over-the-air code push\.[\s\S]*?next launch\.\n',
        '',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit('expected to remove the Shorebird comment block')

    # No updater in this build, so the Shorebird asset is dead weight.
    text, count = re.subn(r'(?m)^    - shorebird\.yaml\n', '', text)
    if count != 1:
        raise SystemExit('expected one shorebird.yaml asset entry')

    pubspec.write_text(text)

    for source, target in STUBS.items():
        source_path = ROOT / source
        target_path = ROOT / target
        if not source_path.is_file():
            raise SystemExit(f'missing F-Droid stub: {source}')
        shutil.copyfile(source_path, target_path)

    leftovers = [
        name
        for name in (*PLUGIN_DEPENDENCIES, 'shorebird.yaml')
        if name in pubspec.read_text()
    ]
    if leftovers:
        raise SystemExit(f'pubspec.yaml still mentions {leftovers}')

    for target in STUBS.values():
        body = (ROOT / target).read_text()
        if 'package:in_app_' in body:
            raise SystemExit(f'store plugin import still in {target}')

    # Tests that import the removed plugins or assert the removed pubspec lines
    # cannot compile in the F-Droid tree; F-Droid does not run them, delete them
    # so a local `flutter test` in the prepared tree stays consistent.
    for rel in STORE_ONLY_TESTS:
        path = ROOT / rel
        if not path.is_file():
            raise SystemExit(f'missing store-only test: {rel}')
        path.unlink()


if __name__ == '__main__':
    main()
