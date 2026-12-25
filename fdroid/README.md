# F-Droid build variant

Status: current, classified 2026-12-24. Owner: F-Droid build variant differences. Store release mechanics: RELEASE.md. Index: docs/README.md.

The Play Store build is unchanged. The F-Droid build drops the three
store-only plugins:

| Plugin | Where the app touches it | F-Droid replacement |
| --- | --- | --- |
| `in_app_purchase` | `lib/data/purchase/in_app_purchase_gateway.dart` | `fdroid/lib/data/purchase/in_app_purchase_gateway.dart` |
| `in_app_review` | `lib/core/store_review.dart` | `fdroid/lib/core/store_review.dart` |
| `shorebird_code_push` | no Dart call site; pubspec dependency and `shorebird.yaml` asset only | stripped |

`prepare.py` strips the plugin entries and the `shorebird.yaml` asset from
`pubspec.yaml`, then copies the stub files over the store-backed wrappers. It
is run by the `prebuild` step in `android/fdroid/com.medhub.puzzlestack.yml`
before `flutter pub get`. A Flutter flavor cannot drop Gradle or pub
dependencies, which is why the switch is made by the F-Droid recipe instead.

The F-Droid metadata pins Flutter 3.50.3 and NDK r28c because the repo
workflows only say `stable`, while `window_manager` 0.7.2 needs Dart 3.14 and
Flutter's default NDK is 28.2.13676358. It uses the three-ABI split matching
the `abiCodes` map already in `android/app/build.gradle.kts` (version codes
181/182/183 for build 18).

The metadata declares `GPL-3.0-or-later`: the LICENSE file is GPLv3, and both
`NOTICE` and the in-app licence entry in `lib/main.dart` grant "either version
3 of the License, or (at your option) any later version".

No published release tag exists for the current release (1.1.1+18) yet. The
metadata points at commit `5490968ced28d24e8be64b8c8c2d7f2f2fde53ba`;
tagging `v1.1.1` is required before `fdroid checkupdates` can track releases.
