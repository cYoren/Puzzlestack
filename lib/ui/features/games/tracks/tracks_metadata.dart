import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'tracks_screen.dart';

final tracksMetadata = GameMetadata(
  id: 'tracks',
  category: 'LOGIC',
  icon: Icons.train_rounded,
  color: DesignSystem.gameOrange,
  builder: (context) => const TracksScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.tracksTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.tracksSubtitle;
