import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'castle_wall_screen.dart';

/// Castle Wall enters in the Library, Logic room, at feed size 5x5.
/// Deck promotion waits on cold plays: the arrow counts wall running
/// the same way, not cells seen, and a Yajilin player has to unlearn
/// the other reading first.
final castleWallMetadata = GameMetadata(
  id: 'castle_wall',
  category: 'LOGIC',
  icon: Icons.castle_rounded,
  color: DesignSystem.gameAmber,
  builder: (context) => const CastleWallScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.castleWallTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.castleWallSubtitle;
