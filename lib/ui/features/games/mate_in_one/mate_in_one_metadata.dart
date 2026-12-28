import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'mate_in_one_screen.dart';

/// Library only, never the feed: chess movement is outside knowledge.
/// See NOTES.md for the catalog entry this needs at integration.
final mateInOneMetadata = GameMetadata(
  id: 'mate_in_one',
  category: 'LOGIC',
  icon: Icons.extension_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const MateInOneScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.mateInOneTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.mateInOneSubtitle;
