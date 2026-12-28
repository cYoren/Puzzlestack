import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'linjat_screen.dart';

final linjatMetadata = GameMetadata(
  id: 'linjat',
  category: 'LOGIC',
  icon: Icons.horizontal_rule_rounded,
  color: DesignSystem.gameTeal,
  builder: (context) => const LinjatScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.linjatTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.linjatSubtitle;
