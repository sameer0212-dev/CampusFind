import 'package:flutter/material.dart';

import '../campus_theme_assets.dart';
import '../campus_theme_definition.dart';
import '../campus_theme_tokens.dart';
import '../theme_decorations.dart';

/// Spider-Man inspired theme: bold red, royal blue, electric blue, crisp light canvas.
final CampusThemeDefinition webSlingerTheme = _buildWebSlingerTheme();

CampusThemeDefinition _buildWebSlingerTheme() {
  const id = 'web_slinger';
  const shortName = 'Web Slinger';
  const primary = Color(0xFFC81E2B);
  const secondary = Color(0xFF14357A);
  const tertiary = Color(0xFF2589FF);
  const bg = Color(0xFFF5F8FE);
  const surface = Color(0xFFFFFFFF);
  const textPrimary = Color(0xFF0E1D3A);
  const textMuted = Color(0xFF4B5E7E);
  const border = Color(0xFFD6E0F0);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFFDE6E8),
    onPrimaryContainer: const Color(0xFF7A0D16),
    secondary: secondary,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFDCE7FB),
    onSecondaryContainer: const Color(0xFF0E2558),
    tertiary: tertiary,
    onTertiary: Colors.white,
    tertiaryContainer: const Color(0xFFE0F0FF),
    onTertiaryContainer: const Color(0xFF0B3D78),
    surface: bg,
    onSurface: textPrimary,
    onSurfaceVariant: textMuted,
    surfaceContainerLowest: surface,
    surfaceContainerLow: const Color(0xFFEEF3FC),
    surfaceContainer: const Color(0xFFE6EEF9),
    surfaceContainerHigh: const Color(0xFFDBE5F5),
    surfaceContainerHighest: const Color(0xFFD0DDF1),
    outline: const Color(0xFF8FA3C4),
    outlineVariant: border,
    error: const Color(0xFFB42318),
    onError: Colors.white,
    errorContainer: const Color(0xFFFEE4E2),
    onErrorContainer: const Color(0xFF7A271A),
  );

  const tokens = CampusThemeTokens(
    themeId: id,
    themeShortName: shortName,
    patternPainterBuilder: WebPatternPainter.new,
    assets: CampusThemeAssets(
      emblemAsset: 'assets/themes/web_slinger/emblem.jpg',
      heroAsset: 'assets/themes/web_slinger/hero.jpg',
      backgroundAsset: 'assets/themes/web_slinger/hero.jpg',
      emptyStateAsset: 'assets/themes/web_slinger/empty_state.jpg',
      backgroundOpacity: 0.10,
      heroOverlayOpacity: 0.28,
      aiOverlayOpacity: 0.84,
    ),
    brandGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFC81E2B), Color(0xFF14357A)],
    ),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFF0E2558), Color(0xFF18459B), Color(0xFFC81E2B)],
    ),
    aiSurfaceGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFEEF4FF), Color(0xFFFDF2F3)],
    ),
    aiBorderColor: Color(0xFF93C5FD),
    aiAccentColor: Color(0xFF1D4ED8),
    navBackground: Color(0xF5FFFFFF),
    subtleBorder: border,
    cardHoverBorder: tertiary,
    selectedCardBorder: primary,
    selectedCardTint: Color(0xFFFEF2F3),
    accentGlow: Color(0x332589FF),
    patternColor: Color(0x1414357A),
    patternSecondaryColor: Color(0x12C81E2B),
    cardRadius: 18,
    elevatedShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x1214357A),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
    lostBg: Color(0xFFFDECEC),
    lostFg: Color(0xFFB42318),
    foundBg: Color(0xFFE6F4F1),
    foundFg: Color(0xFF0F6B5D),
    openBg: Color(0xFFE8F1FF),
    openFg: secondary,
    claimedBg: Color(0xFFFFF4E0),
    claimedFg: Color(0xFFB54708),
    resolvedBg: Color(0xFFE6F6EC),
    resolvedFg: Color(0xFF1E7E3E),
    archivedBg: Color(0xFFE9EEF5),
    archivedFg: Color(0xFF475569),
    approvedBg: Color(0xFFE6F6EC),
    approvedFg: Color(0xFF1E7E3E),
    rejectedBg: Color(0xFFFDECEC),
    rejectedFg: Color(0xFFB42318),
    withdrawnBg: Color(0xFFECEFF3),
    withdrawnFg: Color(0xFF475569),
    pendingBg: Color(0xFFFFF4E0),
    pendingFg: Color(0xFFB54708),
    statLostAccent: primary,
    statFoundAccent: tertiary,
    statResolvedAccent: Color(0xFF1E7E3E),
    confidenceHigh: Color(0xFF1E7E3E),
    confidenceMedium: Color(0xFFB54708),
    confidenceLow: Color(0xFF475569),
    handoverDoneBg: Color(0xFFE6F6EC),
    handoverDoneFg: Color(0xFF1E7E3E),
    handoverPendingBg: Color(0xFFFFF4E0),
    handoverPendingFg: Color(0xFFB54708),
    categoryPlaceholderStart: secondary,
    categoryPlaceholderEnd: primary,
    categoryGradients: <String, (Color, Color)>{
      'Electronics': (secondary, tertiary),
      'ID Cards & Documents': (Color(0xFF991B26), primary),
      'Books & Stationery': (Color(0xFF1E3A8A), Color(0xFF3B82F6)),
      'Wallets & Bags': (Color(0xFF1F2937), Color(0xFF475569)),
      'Keys': (Color(0xFF0F766E), Color(0xFF14B8A6)),
      'Accessories': (Color(0xFF7F1D1D), Color(0xFF2563EB)),
    },
  );

  return CampusThemeDefinition(
    id: id,
    name: 'Spider-Man — Web Slinger',
    shortName: shortName,
    subtitle: 'Bold • Energetic • Crisp',
    description:
        'A bright, high-energy red and royal blue palette accented with electric blue and subtle geometric web linework.',
    icon: Icons.hub_rounded,
    swatchColors: const <Color>[primary, secondary, tertiary, bg],
    colorScheme: colorScheme,
    scaffoldBackground: bg,
    tokens: tokens,
  );
}
