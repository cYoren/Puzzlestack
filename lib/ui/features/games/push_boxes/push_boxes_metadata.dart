import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'push_boxes_screen.dart';

final pushBoxesMetadata = GameMetadata(
  id: 'push_boxes',
  category: 'LOGIC',
  icon: Icons.inventory_2_rounded,
  color: DesignSystem.gameAmber,
  builder: (context) => const PushBoxesScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.pushBoxesTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.pushBoxesSubtitle;
