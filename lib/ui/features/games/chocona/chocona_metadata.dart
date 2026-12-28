import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'chocona_screen.dart';

final choconaMetadata = GameMetadata(
  id: 'chocona',
  category: 'LOGIC',
  icon: Icons.crop_square_rounded,
  color: DesignSystem.gameAmber,
  builder: (context) => const ChoconaScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.choconaTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.choconaSubtitle;
