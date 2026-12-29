import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'subsets_screen.dart';

final subsetsMetadata = GameMetadata(
  id: 'subsets',
  category: 'LOGIC',
  icon: Icons.donut_large_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const SubsetsScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.subsetsTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.subsetsSubtitle;
