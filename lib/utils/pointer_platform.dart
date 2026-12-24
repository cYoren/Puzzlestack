import 'package:flutter/material.dart';

/// Whether the app is running where people play with a mouse and keyboard
/// (Windows, macOS, Linux), so instructions should say "click" and "arrow
/// keys" rather than "tap" and "swipe".
///
/// Read from the theme, not from `Platform`, so a widget test can set it with
/// `ThemeData(platform: …)` and the web build follows the browser's platform.
bool usesPointer(BuildContext context) {
  switch (Theme.of(context).platform) {
    case TargetPlatform.windows:
    case TargetPlatform.macOS:
    case TargetPlatform.linux:
      return true;
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.fuchsia:
      return false;
  }
}
