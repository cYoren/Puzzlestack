import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'spokes_screen.dart';

final spokesMetadata = GameMetadata(
  id: 'spokes',
  category: 'LOGIC',
  icon: Icons.hub_rounded,
  color: DesignSystem.gameCyan,
  builder: (context) => const SpokesScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.spokesTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.spokesSubtitle;
