import 'package:flutter/material.dart';
import 'package:puzzle/data/game_metadata.dart';
import 'package:puzzle/l10n/app_localizations.dart';
import 'package:puzzle/utils/design_system.dart';

import 'yin_yang_screen.dart';

final yinYangMetadata = GameMetadata(
  id: 'yin_yang',
  category: 'LOGIC',
  icon: Icons.contrast_rounded,
  color: DesignSystem.gameViolet,
  builder: (context) => const YinYangScreen(),
  titleGetter: _title,
  subtitleGetter: _subtitle,
  popularity: Popularity.default_,
);

String _title(BuildContext context) =>
    AppLocalizations.of(context)!.yinYangTitle;
String _subtitle(BuildContext context) =>
    AppLocalizations.of(context)!.yinYangSubtitle;
