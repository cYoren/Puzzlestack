import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'rule_grids_screen.dart';

final ruleGridsMetadata = GameMetadata(
  id: 'rule_grids',
  category: 'LOGIC',
  icon: Icons.rule_rounded,
  color: DesignSystem.gamePurple,
  builder: (context) => const RuleGridsScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.ruleGridsTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.ruleGridsSubtitle;
