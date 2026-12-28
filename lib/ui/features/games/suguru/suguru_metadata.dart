import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'suguru_screen.dart';

final suguruMetadata = GameMetadata(
  id: 'suguru',
  category: 'LOGIC',
  icon: Icons.grid_view_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const SuguruScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.suguruTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.suguruSubtitle;
