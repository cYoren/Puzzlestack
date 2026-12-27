import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'edge_match_screen.dart';

final edgeMatchMetadata = GameMetadata(
  id: 'edge_match',
  category: 'LOGIC',
  icon: Icons.border_all_rounded,
  color: DesignSystem.gameViolet,
  builder: (context) => const EdgeMatchScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.edgeMatchTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.edgeMatchSubtitle;
