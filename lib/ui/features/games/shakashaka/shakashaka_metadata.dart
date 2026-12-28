import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'shakashaka_screen.dart';

final shakashakaMetadata = GameMetadata(
  id: 'shakashaka',
  category: 'LOGIC',
  icon: Icons.change_history,
  color: DesignSystem.gameTeal,
  builder: (context) => const ShakashakaScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.shakashakaTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.shakashakaSubtitle;
