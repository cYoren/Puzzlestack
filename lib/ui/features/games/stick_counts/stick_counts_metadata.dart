import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'stick_counts_screen.dart';

final stickCountsMetadata = GameMetadata(
  id: 'stick_counts',
  category: 'LOGIC',
  icon: Icons.drag_handle_rounded,
  color: DesignSystem.gameAmber,
  builder: (context) => const StickCountsScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.stickCountsTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.stickCountsSubtitle;
