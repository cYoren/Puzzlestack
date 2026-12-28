import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'molecule_slide_screen.dart';

final moleculeSlideMetadata = GameMetadata(
  id: 'molecule_slide',
  category: 'LOGIC',
  icon: Icons.bubble_chart_rounded,
  color: DesignSystem.gameCyan,
  builder: (context) => const MoleculeSlideScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.moleculeSlideTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.moleculeSlideSubtitle;
