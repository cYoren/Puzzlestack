import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'stitches_screen.dart';

final stitchesMetadata = GameMetadata(
  id: 'stitches',
  category: 'LOGIC',
  icon: Icons.gesture_rounded,
  color: DesignSystem.gamePink,
  builder: (context) => const StitchesScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.stitchesTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.stitchesSubtitle;
