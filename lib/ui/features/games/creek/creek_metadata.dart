import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'creek_screen.dart';

final creekMetadata = GameMetadata(
  id: 'creek',
  category: 'LOGIC',
  icon: Icons.waves_rounded,
  color: DesignSystem.gameTeal,
  builder: (context) => const CreekScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.creekTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.creekSubtitle;
