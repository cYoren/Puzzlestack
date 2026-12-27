import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'aquarium_screen.dart';

final aquariumMetadata = GameMetadata(
  id: 'aquarium',
  category: 'LOGIC',
  icon: Icons.water_rounded,
  color: DesignSystem.gameCyan,
  builder: (context) => const AquariumScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.aquariumTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.aquariumSubtitle;
