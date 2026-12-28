import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'undead_screen.dart';

final undeadMetadata = GameMetadata(
  id: 'undead',
  category: 'LOGIC',
  icon: Icons.visibility_off_rounded,
  color: DesignSystem.gameViolet,
  builder: (context) => const UndeadScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.undeadTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.undeadSubtitle;
