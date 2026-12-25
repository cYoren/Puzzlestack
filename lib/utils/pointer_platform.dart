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

/// English guide text reworded for a mouse: "Tap a cell" → "Click a cell",
/// "Swipe left" → "Drag left", "Long press" → "Press and hold", "your
/// finger" → "the mouse". The how-to-play guides are English-only, so this
/// is enough to keep them from telling a desktop player to tap.
String pointerWording(String text) {
  String keepCase(String word, String replacement) {
    if (word == word.toUpperCase() && word != word.toLowerCase()) {
      return replacement.toUpperCase();
    }
    if (word[0] == word[0].toUpperCase()) {
      return replacement[0].toUpperCase() + replacement.substring(1);
    }
    return replacement;
  }

  String swap(String input, RegExp pattern, String Function(Match) to) =>
      input.replaceAllMapped(pattern, (m) => keepCase(m[0]!, to(m)));

  const endings = {'': '', 's': 's', 'ped': 'ed', 'ping': 'ing'};
  const longPress = {
    '': 'press and hold',
    'es': 'presses and holds',
    'ed': 'pressed and held',
    'ing': 'pressing and holding',
  };
  const swipe = {
    'e': 'drag',
    'es': 'drags',
    'ed': 'dragged',
    'ing': 'dragging',
  };

  // Advice about the player's own hands or tracing "in the air" is not about
  // the screen ("assign fingers on your hand to suits and tap them").
  if (RegExp(
    r'\b(in the air|your hand)\b',
    caseSensitive: false,
  ).hasMatch(text)) {
    return text;
  }

  var out = text;
  // Touch advice about where a finger rests, in pointer terms.
  out = swap(
    out,
    RegExp(
      r'\byour finger hovering near the screen but avoid resting it',
      caseSensitive: false,
    ),
    (_) => 'your finger light on the mouse button',
  );
  out = swap(
    out,
    RegExp(
      r'\byour finger (?:hovered closely over|close to) the screen\b',
      caseSensitive: false,
    ),
    (_) => 'the pointer near the middle of the screen',
  );
  out = swap(
    out,
    RegExp(
      r'\byour (?:fingers|thumbs)(?: hovering)? (?:over|near) ((?:all three |both |the )?buttons)\b',
      caseSensitive: false,
    ),
    (m) => 'the pointer near ${m[1]}',
  );
  // A desktop has a keyboard already: no field to open it, Enter to submit.
  out = swap(
    out,
    RegExp(
      r'\btap the text (input )?field to open (?:the|your) keyboard\b',
      caseSensitive: false,
    ),
    (m) => 'click the text ${m[1] ?? ''}field',
  );
  out = swap(
    out,
    RegExp(r'\bpress submit on the keyboard\b', caseSensitive: false),
    (_) => 'press Enter',
  );
  out = swap(
    out,
    RegExp(r'\bpress and hold your finger\b', caseSensitive: false),
    (_) => 'press and hold the mouse button',
  );
  out = swap(
    out,
    RegExp(r'\bplace your finger\b', caseSensitive: false),
    (_) => 'place the pointer',
  );
  out = swap(
    out,
    RegExp(r'\b(release|lift) your fingers?\b', caseSensitive: false),
    (_) => 'release the mouse button',
  );
  out = swap(
    out,
    RegExp(r'\bfollows your finger\b', caseSensitive: false),
    (_) => 'follows the pointer',
  );
  out = swap(
    out,
    RegExp(r'\b(drag|slide|move|swipe) your finger\b', caseSensitive: false),
    (m) =>
        '${m[1]!.toLowerCase() == 'swipe' ? 'drag' : m[1]!.toLowerCase()} the mouse',
  );
  out = swap(
    out,
    RegExp(r'\bwith your finger\b', caseSensitive: false),
    (_) => 'with the mouse',
  );
  out = swap(
    out,
    RegExp(
      r'\b(moving|ahead of|rather than) your finger\b',
      caseSensitive: false,
    ),
    (m) => '${m[1]!.toLowerCase()} the pointer',
  );
  out = swap(
    out,
    RegExp(r'\blong[- ]press(es|ed|ing)?\b', caseSensitive: false),
    (m) => longPress[m[1]?.toLowerCase() ?? '']!,
  );
  out = swap(
    out,
    RegExp(r'\b(?:double|dbl)[- ]tap(s|ped|ping)?\b', caseSensitive: false),
    (m) => 'double-click${endings[m[1]?.toLowerCase() ?? '']}',
  );
  out = swap(
    out,
    RegExp(r'\btap(s|ped|ping)?\b', caseSensitive: false),
    (m) => 'click${endings[m[1]?.toLowerCase() ?? '']}',
  );
  // In a slide-the-tiles guide a swipe is a move, whatever makes it.
  out = swap(
    out,
    RegExp(r'\b(every|your|only) swipe(s?)\b', caseSensitive: false),
    (m) => '${m[1]!.toLowerCase()} move${m[2]}',
  );
  out = swap(
    out,
    RegExp(r'\bswip(e|es|ed|ing)\b', caseSensitive: false),
    (m) => swipe[m[1]!.toLowerCase()]!,
  );
  // "Swipe or drag" and "tap or click" now say the same word twice.
  out = out.replaceAllMapped(
    RegExp(r'\b((?:drag|click)\w*) or \1\b', caseSensitive: false),
    (m) => m[1]!,
  );
  return out;
}

/// [text] as the platform should say it: [pointerWording] on mouse and
/// keyboard platforms, unchanged on touch. For English-only copy; localized
/// strings get a `<key>Desktop` variant instead.
String pointerText(BuildContext context, String text) =>
    usesPointer(context) ? pointerWording(text) : text;
