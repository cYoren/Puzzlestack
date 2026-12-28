import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'palisade_screen.dart';

final palisadeMetadata = GameMetadata(
  id: 'palisade',
  category: 'LOGIC',
  icon: Icons.grid_3x3_rounded,
  color: DesignSystem.gameAmber,
  builder: (context) => const PalisadeScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.palisadeTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.palisadeSubtitle;
