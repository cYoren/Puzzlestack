import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'aqre_screen.dart';

final aqreMetadata = GameMetadata(
  id: 'aqre',
  category: 'LOGIC',
  icon: Icons.grid_on_rounded,
  color: DesignSystem.gameTeal,
  builder: (context) => const AqreScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.aqreTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.aqreSubtitle;
