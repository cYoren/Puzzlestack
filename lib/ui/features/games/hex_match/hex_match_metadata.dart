import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'hex_match_screen.dart';

final hexMatchMetadata = GameMetadata(
  id: 'hex_match',
  category: 'LOGIC',
  icon: Icons.hexagon_rounded,
  color: DesignSystem.gameTeal,
  builder: (context) => const HexMatchScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.hexMatchTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.hexMatchSubtitle;
