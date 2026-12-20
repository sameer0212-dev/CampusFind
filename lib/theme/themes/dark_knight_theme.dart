import 'package:flutter/material.dart';

import '../campus_theme_assets.dart';
import '../campus_theme_definition.dart';
import '../campus_theme_tokens.dart';
import '../theme_decorations.dart';

/// Batman inspired theme: charcoal slate, minimal borders, muted gold highlights.
final CampusThemeDefinition darkKnightTheme = _buildDarkKnightTheme();

CampusThemeDefinition _buildDarkKnightTheme() {
  const id = 'dark_knight';
  const shortName = 'Dark Knight';
  const primary = Color(0xFFE0B43E);
  const secondary = Color(0xFF8B99AE);
  const tertiary = Color(0xFF64748B);
  const bg = Color(0xFF0E1116);
  const surfaceCard = Color(0xFF171B22);
  const textPrimary = Color(0xFFEDF0F5);
  const textMuted = Color(0xFF9EA8B8);
  const border = Color(0xFF2C323C);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.dark,
  ).copyWith(
    primary: primary,
    onPrimary: const Color(0xFF161306),
    primaryContainer: const Color(0xFF332A12),
    onPrimaryContainer: const Color(0xFFF7E097),
    secondary: secondary,
    onSecondary: const Color(0xFF0F131A),
    secondaryContainer: const Color(0xFF252C36),
    onSecondaryContainer: const Color(0xFFDDE3EC),
    tertiary: tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFF222933),
    onTertiaryContainer: const Color(0xFFCFD8E6),
    surface: bg,
    onSurface: textPrimary,
    onSurfaceVariant: textMuted,
    surfaceContainerLowest: const Color(0xFF13171D),
    surfaceContainerLow: surfaceCard,
    surfaceContainer: const Color(0xFF1E232C),
    surfaceContainerHigh: const Color(0xFF262C37),
    surfaceContainerHighest: const Color(0xFF303846),
    outline: const Color(0xFF566173),
    outlineVariant: border,
    error: const Color(0xFFF87171),
    onError: const Color(0xFF2C0808),
    errorContainer: const Color(0xFF471A1C),
    onErrorContainer: const Color(0xFFFECACA),
  );

  const tokens = CampusThemeTokens(
    themeId: id,
    themeShortName: shortName,
    patternPainterBuilder: SkylinePatternPainter.new,
    assets: CampusThemeAssets(
      emblemAsset: 'assets/themes/dark_knight/emblem.jpg',
      heroAsset: 'assets/themes/dark_knight/hero.jpg',
      backgroundAsset: 'assets/themes/dark_knight/hero.jpg',
      emptyStateAsset: 'assets/themes/dark_knight/empty_state.jpg',
      backgroundOpacity: 0.22,
      heroOverlayOpacity: 0.24,
      aiOverlayOpacity: 0.74,
    ),
    brandGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF2A2F38), Color(0xFF111419)],
    ),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF12161C), Color(0xFF1E242D), Color(0xFF2E3238)],
    ),
    aiSurfaceGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF1A1F27), Color(0xFF222018)],
    ),
    aiBorderColor: Color(0x66E0B43E),
    aiAccentColor: Color(0xFFE8C152),
    navBackground: Color(0xF0111419),
    subtleBorder: border,
    cardHoverBorder: primary,
    selectedCardBorder: primary,
    selectedCardTint: Color(0xFF212420),
    accentGlow: Color(0x2AE0B43E),
    patternColor: Color(0x1EE0B43E),
    patternSecondaryColor: Color(0x1FFFFFFF),
    cardRadius: 14,
    elevatedShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x47000000),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
    lostBg: Color(0xFF33191B),
    lostFg: Color(0xFFFCA5A5),
    foundBg: Color(0xFF152A29),
    foundFg: Color(0xFF5EEAD4),
    openBg: Color(0xFF2A261A),
    openFg: Color(0xFFF2CC59),
    claimedBg: Color(0xFF332614),
    claimedFg: Color(0xFFFCD34D),
    resolvedBg: Color(0xFF152B20),
    resolvedFg: Color(0xFF86EFAC),
    archivedBg: Color(0xFF232830),
    archivedFg: Color(0xFFA9B2C0),
    approvedBg: Color(0xFF152B20),
    approvedFg: Color(0xFF86EFAC),
    rejectedBg: Color(0xFF33191B),
    rejectedFg: Color(0xFFFCA5A5),
    withdrawnBg: Color(0xFF232830),
    withdrawnFg: Color(0xFFA9B2C0),
    pendingBg: Color(0xFF332614),
    pendingFg: Color(0xFFFCD34D),
    statLostAccent: Color(0xFFF87171),
    statFoundAccent: primary,
    statResolvedAccent: Color(0xFF4ADE80),
    confidenceHigh: Color(0xFF86EFAC),
    confidenceMedium: Color(0xFFF2CC59),
    confidenceLow: Color(0xFFA9B2C0),
    handoverDoneBg: Color(0xFF152B20),
    handoverDoneFg: Color(0xFF86EFAC),
    handoverPendingBg: Color(0xFF332614),
    handoverPendingFg: Color(0xFFFCD34D),
    categoryPlaceholderStart: Color(0xFF161A21),
    categoryPlaceholderEnd: Color(0xFF2E3542),
    categoryGradients: <String, (Color, Color)>{
      'Electronics': (Color(0xFF13171D), Color(0xFF2B3442)),
      'ID Cards & Documents': (Color(0xFF1F242C), Color(0xFF5C4B1D)),
      'Books & Stationery': (Color(0xFF1A1F27), Color(0xFF394250)),
      'Wallets & Bags': (Color(0xFF111419), Color(0xFF292E36)),
      'Keys': (Color(0xFF242118), Color(0xFF735D21)),
      'Accessories': (Color(0xFF171B21), Color(0xFF434C5B)),
    },
  );

  return CampusThemeDefinition(
    id: id,
    name: 'Batman — Dark Knight',
    shortName: shortName,
    subtitle: 'Minimal • Sleek • Atmospheric',
    description:
        'Charcoal slate surfaces, sharp minimalist borders, muted golden highlights, and an abstract skyline silhouette.',
    icon: Icons.nights_stay_rounded,
    swatchColors: const <Color>[
      Color(0xFF171A1F),
      Color(0xFF2B3038),
      primary,
      Color(0xFF0F1216),
    ],
    colorScheme: colorScheme,
    scaffoldBackground: bg,
    tokens: tokens,
  );
}
