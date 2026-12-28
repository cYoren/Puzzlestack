import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'cave_screen.dart';

/// Cave, Library, Logic. A variant of Kurodoko, labelled as one in
/// the subtitle and the guide: the sightline reading is Kurodoko's,
/// but walls may touch and every wall group must reach the edge,
/// unlike Kurodoko. Library only, never a Deck slot of its own.
final caveMetadata = GameMetadata(
  id: 'cave',
  category: 'LOGIC',
  icon: Icons.terrain_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const CaveScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.caveTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.caveSubtitle;
