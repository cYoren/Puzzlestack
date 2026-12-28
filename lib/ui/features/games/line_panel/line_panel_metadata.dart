import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'line_panel_screen.dart';

final linePanelMetadata = GameMetadata(
  id: 'line_panel',
  category: 'LOGIC',
  icon: Icons.route_rounded,
  color: DesignSystem.gameIndigo,
  builder: (context) => const LinePanelScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.linePanelTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.linePanelSubtitle;
