import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'black_box_screen.dart';

final blackBoxMetadata = GameMetadata(
  id: 'black_box',
  category: 'LOGIC',
  icon: Icons.radar_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const BlackBoxScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.blackBoxTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.blackBoxSubtitle;
