import 'package:flutter/material.dart';

import '../campus_theme_assets.dart';
import '../campus_theme_definition.dart';
import '../campus_theme_tokens.dart';
import '../theme_decorations.dart';

/// Avengers: Doomsday inspired theme: deep crimson, graphite, metallic gold.
final CampusThemeDefinition doomsdayTheme = _buildDoomsdayTheme();

CampusThemeDefinition _buildDoomsdayTheme() {
  const id = 'doomsday';
  const shortName = 'Doomsday';
  const primary = Color(0xFFD92638);
  const secondary = Color(0xFFD4AF37);
  const tertiary = Color(0xFF9F1D2C);
  const bg = Color(0xFF100C11);
  const surfaceCard = Color(0xFF19131B);
  const textPrimary = Color(0xFFF4F1F4);
  const textMuted = Color(0xFFB5AAB5);
  const border = Color(0xFF3A2730);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.dark,
  ).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFF47121B),
    onPrimaryContainer: const Color(0xFFFFD8DC),
    secondary: secondary,
    onSecondary: const Color(0xFF1A1404),
    secondaryContainer: const Color(0xFF382D12),
    onSecondaryContainer: const Color(0xFFF6DF96),
    tertiary: tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFF3B1520),
    onTertiaryContainer: const Color(0xFFF7CED5),
    surface: bg,
    onSurface: textPrimary,
    onSurfaceVariant: textMuted,
    surfaceContainerLowest: const Color(0xFF151017),
    surfaceContainerLow: surfaceCard,
    surfaceContainer: const Color(0xFF211822),
    surfaceContainerHigh: const Color(0xFF2B1F2C),
    surfaceContainerHighest: const Color(0xFF362637),
    outline: const Color(0xFF6B4C58),
    outlineVariant: border,
    error: const Color(0xFFFF6B76),
    onError: const Color(0xFF38050B),
    errorContainer: const Color(0xFF54141D),
    onErrorContainer: const Color(0xFFFFD6DA),
  );

  const tokens = CampusThemeTokens(
    themeId: id,
    themeShortName: shortName,
    patternPainterBuilder: HexGridPatternPainter.new,
    assets: CampusThemeAssets(
      emblemAsset: 'assets/themes/doomsday/emblem.jpg',
      heroAsset: 'assets/themes/doomsday/hero.jpg',
      backgroundAsset: 'assets/themes/doomsday/hero.jpg',
      emptyStateAsset: 'assets/themes/doomsday/empty_state.jpg',
      backgroundOpacity: 0.24,
      heroOverlayOpacity: 0.22,
      aiOverlayOpacity: 0.72,
    ),
    brandGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[primary, Color(0xFF6B0F1A)],
    ),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF191218), Color(0xFF3E1019), Color(0xFF7A1826)],
    ),
    aiSurfaceGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF26171C), Color(0xFF1E1915)],
    ),
    aiBorderColor: Color(0x88D4AF37),
    aiAccentColor: Color(0xFFE5C158),
    navBackground: Color(0xF0151116),
    subtleBorder: Color(0xFF38272E),
    cardHoverBorder: secondary,
    selectedCardBorder: Color(0xFFE5C158),
    selectedCardTint: Color(0xFF26161C),
    accentGlow: Color(0x38D92638),
    patternColor: Color(0x1CD4AF37),
    patternSecondaryColor: Color(0x20D92638),
    cardRadius: 16,
    elevatedShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x4D000000),
        blurRadius: 20,
        offset: Offset(0, 8),
      ),
    ],
    lostBg: Color(0xFF3B151B),
    lostFg: Color(0xFFFF8C94),
    foundBg: Color(0xFF122C2A),
    foundFg: Color(0xFF5EEAD4),
    openBg: Color(0xFF2F1D18),
    openFg: Color(0xFFF3CF6B),
    claimedBg: Color(0xFF382714),
    claimedFg: Color(0xFFFBBF24),
    resolvedBg: Color(0xFF132E20),
    resolvedFg: Color(0xFF6EE7B7),
    archivedBg: Color(0xFF262228),
    archivedFg: Color(0xFFB5AEB7),
    approvedBg: Color(0xFF132E20),
    approvedFg: Color(0xFF6EE7B7),
    rejectedBg: Color(0xFF3B151B),
    rejectedFg: Color(0xFFFF8C94),
    withdrawnBg: Color(0xFF262228),
    withdrawnFg: Color(0xFFB5AEB7),
    pendingBg: Color(0xFF382714),
    pendingFg: Color(0xFFFBBF24),
    statLostAccent: Color(0xFFE04152),
    statFoundAccent: secondary,
    statResolvedAccent: Color(0xFF4ADE80),
    confidenceHigh: Color(0xFF6EE7B7),
    confidenceMedium: Color(0xFFF3CF6B),
    confidenceLow: Color(0xFFB5AEB7),
    handoverDoneBg: Color(0xFF132E20),
    handoverDoneFg: Color(0xFF6EE7B7),
    handoverPendingBg: Color(0xFF382714),
    handoverPendingFg: Color(0xFFFBBF24),
    categoryPlaceholderStart: Color(0xFF2C1018),
    categoryPlaceholderEnd: Color(0xFF7F1D2D),
    categoryGradients: <String, (Color, Color)>{
      'Electronics': (Color(0xFF1E1319), Color(0xFF7F1D2D)),
      'ID Cards & Documents': (Color(0xFF3A1019), Color(0xFFB91C2C)),
      'Books & Stationery': (Color(0xFF252028), Color(0xFF5C4B28)),
      'Wallets & Bags': (Color(0xFF18151A), Color(0xFF3A323A)),
      'Keys': (Color(0xFF2C2314), Color(0xFF8C6D23)),
      'Accessories': (Color(0xFF31101C), Color(0xFF8A1F38)),
    },
  );

  return CampusThemeDefinition(
    id: id,
    name: 'Avengers: Doomsday — Doomsday',
    shortName: shortName,
    subtitle: 'Cinematic • Powerful • Futuristic',
    description:
        'Deep crimson and near-black graphite surfaces paired with restrained metallic gold and abstract sci-fi grid geometry.',
    icon: Icons.hexagon_outlined,
    swatchColors: const <Color>[
      Color(0xFFB91C2C),
      Color(0xFF131116),
      secondary,
      Color(0xFF231C22),
    ],
    colorScheme: colorScheme,
    scaffoldBackground: bg,
    tokens: tokens,
  );
}
