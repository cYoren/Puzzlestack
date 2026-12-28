import 'package:flutter/material.dart';

class DesignSystem {
  // --- Elegant Typographic System (Scale) ---
  static const double fontSizeHero = 36.0;
  static const double fontSize3XL = 28.0;
  static const double fontSize2XL = 24.0;
  static const double fontSizeXL = 20.0;
  static const double fontSizeLG = 18.0;
  static const double fontSizeMD = 16.0;
  static const double fontSizeSM = 14.0;
  static const double fontSizeXS = 13.0;
  static const double fontSize2XS = 12.0;

  // --- Strict Spacing Grid ---
  static const double spaceXS = 6.0;
  static const double spaceSM = 10.0;
  static const double spaceMD = 16.0;
  static const double spaceLG = 20.0;
  static const double spaceXL = 28.0;
  static const double space2XL = 32.0;
  static const double space3XL = 48.0;

  static const double radiusXS = 8.0;
  static const double radiusSM = 12.0;
  static const double radiusMD = 16.0;
  static const double radiusLG = 24.0;
  static const double radiusXL = 32.0;
  static const double radius2XL = 40.0;
  static const double radiusFull = 999.0;

  // --- Puzzlestack Brand Colors ---
  // Deep indigo + amber, matching the app icon's cascading-card mark.
  static const Color primary = Color(0xFF4338CA); // Indigo 700
  static const Color primaryShadow = Color(0xFF3730A3); // Indigo 800
  static const Color accentBerry =
      Color(0xFFD97706); // Amber 600 (brand accent, was pink)
  static const Color accentEmerald = Color(0xFF10B981);
  static const Color accentAmber = Color(0xFFD97706);
  static const Color accentTeal = Color(0xFF0D9488);
  static const Color success = Color(0xFF10B981);
  static const Color error = Color(0xFFEF4444);
  static const Color warning = Color(0xFFF59E0B);

  // --- The deck -------------------------------------------------------------
  // Puzzlestack is a deck of paper puzzle cards. The bed is warm paper, the
  // card is lighter paper, everything is drawn in ink, and exactly one colour
  // is allowed on top: indigo, and only where something is live (selection,
  // progress, a primary action). No pastel tiles, no per-category hues.
  static const Color paper = Color(0xFFEBE6D8);
  static const Color card = Color(0xFFFFFEFB);
  static const Color hair = Color(0xFFD8D1BE);
  static const Color cardInk = Color(0xFF14130E);
  static const Color cardMuted = Color(0xFF6B6659);
  static const Color signal = primary;
  static const Color solved = Color(0xFF0F7A5A);

  static const Color paperDark = Color(0xFF08080A);
  static const Color cardDark = Color(0xFF141416);
  static const Color hairDark = Color(0xFF26262A);
  static const Color cardInkDark = Color(0xFFF1EFE7);
  static const Color cardMutedDark = Color(0xFF9C988C);
  static const Color signalDark = Color(0xFF9C97FF);
  static const Color solvedDark = Color(0xFF34D399);

  /// Card shadow: a real offset plus a soft blur, never a coloured halo.
  static List<BoxShadow> deckShadow(Brightness brightness, {double lift = 1}) {
    if (brightness == Brightness.dark) return const [];
    return [
      BoxShadow(
        color: const Color(0xFF3A3423).withValues(alpha: 0.10 * lift),
        offset: Offset(0, 2 * lift),
        blurRadius: 4 * lift,
      ),
      BoxShadow(
        color: const Color(0xFF3A3423).withValues(alpha: 0.07 * lift),
        offset: Offset(0, 12 * lift),
        blurRadius: 28 * lift,
      ),
    ];
  }

  // --- Light Theme Colors ---
  static const Color background = paper;
  static const Color surface = card;
  static const Color ink = cardInk;
  static const Color inkSlate = cardMuted;
  static const Color outline = hair;
  static const Color outlineVariant = Color(0xFFC9C1AD);

  // --- Dark Theme Colors (AMOLED Optimized) ---
  static const Color darkBackground = paperDark;
  static const Color darkSurface = cardDark;
  static const Color darkInk = cardInkDark;
  static const Color darkInkSlate = cardMutedDark;
  static const Color darkOutline = hairDark;
  static const Color darkOutlineVariant = Color(0xFF3A3A3F);

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// The single live colour for the current brightness.
  static Color accent(BuildContext context) =>
      _isDark(context) ? signalDark : signal;

  /// Text and glyphs that sit on the live colour.
  static Color onAccent(BuildContext context) =>
      _isDark(context) ? const Color(0xFF0B0A1A) : Colors.white;

  /// Text and glyphs that sit on an arbitrary fill: white on a dark colour,
  /// near-black on a light one. Used for the success, amber and berry buttons
  /// that are not the live colour but still have to read.
  static Color onColor(Color background, {Color? over}) {
    final Color fill = background.a < 1.0 && over != null
        ? Color.alphaBlend(background, over)
        : background;
    final double luminance = fill.computeLuminance();
    const Color dark = Color(0xFF000000);
    final double withWhite = 1.05 / (luminance + 0.05);
    final double withDark = (luminance + 0.05) / (dark.computeLuminance() + 0.05);
    return withWhite >= withDark ? Colors.white : dark;
  }

  static Color muted(BuildContext context) =>
      _isDark(context) ? cardMutedDark : cardMuted;

  static Color hairline(BuildContext context) =>
      _isDark(context) ? hairDark : hair;

  static Color paperOf(BuildContext context) =>
      _isDark(context) ? paperDark : paper;

  static Color cardOf(BuildContext context) =>
      _isDark(context) ? cardDark : card;

  // --- Responsive Breakpoints ---
  static const double mobileMax = 600;
  static const double tabletMax = 1024;
  static const double desktopMax = 1440;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < mobileMax;
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    return width >= mobileMax && width < tabletMax;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= tabletMax;

  static double responsiveWidth(BuildContext context,
      {double mobile = 1.0, double tablet = 0.8, double desktop = 0.6}) {
    final width = MediaQuery.of(context).size.width;
    final factor = width >= tabletMax
        ? desktop
        : width >= mobileMax
            ? tablet
            : mobile;
    return width * factor;
  }

  // --- Animation Durations ---
  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationNormal = Duration(milliseconds: 250);
  static const Duration durationSlow = Duration(milliseconds: 400);
  static const Duration durationVerySlow = Duration(milliseconds: 600);

  // --- Animation Curves ---
  static const Curve curveFast = Curves.easeOut;
  static const Curve curveNormal = Curves.easeOutCubic;
  static const Curve curveSlow = Curves.easeOutExpo;
  static const Curve curveBounce = Curves.elasticOut;

  // --- Touch Targets (Accessibility) ---
  static const double minTouchTarget = 48.0;
  static const double recommendedTouchTarget = 56.0;

  // --- Theme Building (cached) ---
  static final ThemeData lightTheme = _buildTheme(Brightness.light);
  static final ThemeData darkTheme = _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color bgColor = isDark ? darkBackground : background;
    final Color surfColor = isDark ? darkSurface : surface;
    final Color mainInk = isDark ? darkInk : ink;
    final Color subInk = isDark ? darkInkSlate : inkSlate;
    final Color outColor = isDark ? darkOutline : outline;
    final Color outVarColor = isDark ? darkOutlineVariant : outlineVariant;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Geist',
      scaffoldBackgroundColor: bgColor,
      colorScheme: isDark
          ? ColorScheme.dark(
              primary: signalDark,
              onPrimary: const Color(0xFF0B0A1A),
              secondary: accentBerry,
              onSecondary: Colors.white,
              surface: surfColor,
              onSurface: mainInk,
              error: error,
              onError: Colors.white,
              outline: outColor,
              outlineVariant: outVarColor,
              surfaceContainerLowest: paperDark,
              surfaceContainerLow: cardDark,
              surfaceContainer: cardDark,
              surfaceContainerHigh: const Color(0xFF1C1C1F),
              surfaceContainerHighest: const Color(0xFF242428),
            )
          : ColorScheme.light(
              primary: signal,
              onPrimary: Colors.white,
              secondary: accentBerry,
              onSecondary: Colors.white,
              surface: surfColor,
              onSurface: mainInk,
              error: error,
              onError: Colors.white,
              outline: outColor,
              outlineVariant: outVarColor,
              surfaceContainerLowest: card,
              surfaceContainerLow: card,
              surfaceContainer: const Color(0xFFF7F3E9),
              surfaceContainerHigh: const Color(0xFFEBE5D6),
              surfaceContainerHighest: const Color(0xFFE3DBC8),
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: mainInk,
        elevation: 0,
        centerTitle: true,
        scrolledUnderElevation: 0,
        titleTextStyle: TextStyle(
          fontFamily: 'Bebas Neue',
          color: mainInk,
          fontSize: fontSizeXL,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSizeHero,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: mainInk,
            height: 1.15),
        displayMedium: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSize3XL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: mainInk,
            height: 1.15),
        displaySmall: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSize2XL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: mainInk,
            height: 1.2),
        headlineLarge: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSize3XL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: mainInk,
            height: 1.2),
        headlineMedium: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSize2XL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: mainInk,
            height: 1.25),
        headlineSmall: TextStyle(
            fontFamily: 'Bebas Neue',
            fontSize: fontSizeXL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: mainInk,
            height: 1.25),
        titleLarge: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeXL,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: mainInk,
            height: 1.25),
        titleMedium: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeLG,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.15,
            color: mainInk,
            height: 1.3),
        titleSmall: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeMD,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.15,
            color: mainInk,
            height: 1.3),
        bodyLarge: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeLG,
            fontWeight: FontWeight.w500,
            color: subInk,
            letterSpacing: 0.15,
            height: 1.55),
        bodyMedium: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeMD,
            fontWeight: FontWeight.w500,
            color: subInk,
            letterSpacing: 0.15,
            height: 1.6),
        bodySmall: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeSM,
            fontWeight: FontWeight.w400,
            color: subInk,
            letterSpacing: 0.15,
            height: 1.6),
        labelLarge: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeSM,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.5,
            color: mainInk,
            height: 1.2),
        labelMedium: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSizeXS,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: mainInk,
            height: 1.2),
        labelSmall: TextStyle(
            fontFamily: 'Geist',
            fontSize: fontSize2XS,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
            color: mainInk,
            height: 1.2),
      ),
      iconTheme: IconThemeData(color: mainInk, size: 24),
    );
  }

  // --- Theme Building (Compatibility) ---
  static ThemeData get theme => lightTheme;

  // --- Helper Methods ---
  static EdgeInsets get screenPadding => const EdgeInsets.all(spaceLG);

  static const EdgeInsets paddingXS = EdgeInsets.all(spaceXS);
  static const EdgeInsets paddingSM = EdgeInsets.all(spaceSM);
  static const EdgeInsets paddingMD = EdgeInsets.all(spaceMD);
  static const EdgeInsets paddingLG = EdgeInsets.all(spaceLG);
  static const EdgeInsets paddingXL = EdgeInsets.all(spaceXL);
  static const EdgeInsets padding2XL = EdgeInsets.all(32.0);

  // --- Game Accents ---
  static const Color gameRed = Color(0xFFEF4444);
  static const Color gameBlue = Color(0xFF3B82F6);
  static const Color gameGreen = Color(0xFF22C55E);
  static const Color gamePurple = Color(0xFFA855F7);
  static const Color gameOrange = Color(0xFFF97316);
  static const Color gamePink = Color(0xFFEC4899);
  static const Color gameTeal = Color(0xFF14B8A6);
  static const Color gameIndigo = Color(0xFF6366F1);
  static const Color gameAmber = Color(0xFFEAB308);
  static const Color gameRose = Color(0xFFF43F5E);
  static const Color gameViolet = Color(0xFF8B5CF6);
  static const Color gameCyan = Color(0xFF06B6D4);
  static const Color gameEmerald = Color(0xFF10B981);

  // --- Accessibility Helpers ---
  static String semanticLabel(String text, {String? hint, bool? isButton}) {
    final parts = <String>[text];
    if (isButton == true) parts.add('button');
    if (hint != null) parts.add(hint);
    return parts.join(', ');
  }

  // --- Compatibility Aliases ---
  static const Color lightError = error;
  static const Color lightSurface = surface;
  static const Color darkSurfaceElevated = darkSurface;
  static const Color lightSurfaceElevated = surface;
  static const Color lightOutline = outline;
  static const Color lightOutlineVariant = outlineVariant;
  static const Color lightOnSurfaceMuted = inkSlate;

  static const Color accentIndigo = primary;
  static const Color accentOrange = accentAmber;
  static const Color accentGreen = accentEmerald;
  static const Color accentBlue = gameBlue;
  static const Color accentPurple = gamePurple;
  static const Color accentRed = error;
  static const Color secondary = accentBerry;
}
