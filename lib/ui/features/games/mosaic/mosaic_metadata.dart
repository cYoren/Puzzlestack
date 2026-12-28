import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'mosaic_screen.dart';

final mosaicMetadata = GameMetadata(
  id: 'mosaic',
  category: 'LOGIC',
  icon: Icons.grid_view_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const MosaicScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.mosaicTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.mosaicSubtitle;
