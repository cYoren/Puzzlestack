import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'country_road_screen.dart';

final countryRoadMetadata = GameMetadata(
  id: 'country_road',
  category: 'LOGIC',
  icon: Icons.route_rounded,
  color: DesignSystem.gameGreen,
  builder: (context) => const CountryRoadScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.countryRoadTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.countryRoadSubtitle;
