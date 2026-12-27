import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'lits_screen.dart';

final litsMetadata = GameMetadata(
  id: 'lits',
  category: 'LOGIC',
  icon: Icons.extension_rounded,
  color: DesignSystem.gameTeal,
  builder: (context) => const LitsScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) => AppLocalizations.of(context)!.litsTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.litsSubtitle;
