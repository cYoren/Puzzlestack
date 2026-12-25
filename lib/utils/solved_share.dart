/// Plain-text share material for a solved card.
///
/// The share carries only what is on screen: how long the solve took and the
/// app link. No name, no account, no board and no seed.
library;

import 'deep_link.dart';

/// The browser build the website serves next to its puzzle pages. Its
/// `?game=<slug>` query opens the named puzzle (`lib/utils/deep_link.dart`).
const String shareAppUrl =
    'https://cyoren.github.io/Puzzlestack/app/index.html';

/// The app link, naming the solved puzzle when the id is known.
String solvedShareLink({String? gameId}) {
  if (gameId == null || gameId.isEmpty) return shareAppUrl;
  return '$shareAppUrl?game=${slugFor(gameId)}';
}

/// A solve time in the share's own words: `41s`, or `1:23` past a minute.
String formatSolvedShareTime(Duration duration) {
  final int totalSeconds = duration.inSeconds < 1 ? 1 : duration.inSeconds;
  if (totalSeconds < 60) return '${totalSeconds}s';
  final int minutes = totalSeconds ~/ 60;
  final int seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
