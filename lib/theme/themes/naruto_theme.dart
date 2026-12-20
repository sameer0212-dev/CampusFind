import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../campus_theme_assets.dart';
import '../campus_theme_definition.dart';
import '../campus_theme_tokens.dart';

/// Temporary Naruto-inspired theme demonstrating plug-in extensibility:
/// registered solely by adding [narutoTheme] to `ThemeRegistry.themes`.
final CampusThemeDefinition narutoTheme = _buildNarutoTheme();

CampusThemeDefinition _buildNarutoTheme() {
  const id = 'hidden_leaf';
  const shortName = 'Hidden Leaf';
  const primary = Color(0xFFEA580C);
  const secondary = Color(0xFF1E293B);
  const tertiary = Color(0xFFF59E0B);
  const bg = Color(0xFFFFFBF5);
  const surface = Color(0xFFFFFFFF);
  const textPrimary = Color(0xFF1C1917);
  const textMuted = Color(0xFF6B5E51);
  const border = Color(0xFFEEDCC8);

  final colorScheme = ColorScheme.fromSeed(
    seedColor: primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: const Color(0xFFFFE7D1),
    onPrimaryContainer: const Color(0xFF7C2D12),
    secondary: secondary,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFFE2E8F0),
    onSecondaryContainer: const Color(0xFF0F172A),
    tertiary: tertiary,
    onTertiary: const Color(0xFF1C1302),
    tertiaryContainer: const Color(0xFFFEF3C7),
    onTertiaryContainer: const Color(0xFF78350F),
    surface: bg,
    onSurface: textPrimary,
    onSurfaceVariant: textMuted,
    surfaceContainerLowest: surface,
    surfaceContainerLow: const Color(0xFFFFF5E8),
    surfaceContainer: const Color(0xFFFFECDA),
    surfaceContainerHigh: const Color(0xFFFCE2C8),
    surfaceContainerHighest: const Color(0xFFF5D4B3),
    outline: const Color(0xFFBFA184),
    outlineVariant: border,
    error: const Color(0xFFB42318),
    onError: Colors.white,
    errorContainer: const Color(0xFFFEE4E2),
    onErrorContainer: const Color(0xFF7A271A),
  );

  const tokens = CampusThemeTokens(
    themeId: id,
    themeShortName: shortName,
    patternPainterBuilder: _SpiralWavePatternPainter.new,
    assets: CampusThemeAssets(
      emblemAsset: 'assets/themes/hidden_leaf/emblem.jpg',
      heroAsset: 'assets/themes/hidden_leaf/hero.jpg',
      backgroundAsset: 'assets/themes/hidden_leaf/hero.jpg',
      emptyStateAsset: 'assets/themes/hidden_leaf/empty_state.jpg',
      backgroundOpacity: 0.11,
      heroOverlayOpacity: 0.30,
      aiOverlayOpacity: 0.84,
    ),
    brandGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[primary, tertiary],
    ),
    heroGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[secondary, Color(0xFF9A3412), primary],
    ),
    aiSurfaceGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[Color(0xFFFFF3E0), Color(0xFFFFF9E6)],
    ),
    aiBorderColor: Color(0xFFFDBA74),
    aiAccentColor: Color(0xFFC2410C),
    navBackground: Color(0xF5FFFDF9),
    subtleBorder: border,
    cardHoverBorder: primary,
    selectedCardBorder: primary,
    selectedCardTint: Color(0xFFFFF3E6),
    accentGlow: Color(0x33EA580C),
    patternColor: Color(0x1AEA580C),
    patternSecondaryColor: Color(0x141E293B),
    cardRadius: 18,
    elevatedShadow: <BoxShadow>[
      BoxShadow(
        color: Color(0x18EA580C),
        blurRadius: 18,
        offset: Offset(0, 6),
      ),
    ],
    lostBg: Color(0xFFFDECEC),
    lostFg: Color(0xFFB42318),
    foundBg: Color(0xFFE6F4F1),
    foundFg: Color(0xFF0F6B5D),
    openBg: Color(0xFFFFEBD6),
    openFg: Color(0xFF9A3412),
    claimedBg: Color(0xFFFEF3C7),
    claimedFg: Color(0xFF92400E),
    resolvedBg: Color(0xFFE6F6EC),
    resolvedFg: Color(0xFF1E7E3E),
    archivedBg: Color(0xFFECEAE6),
    archivedFg: Color(0xFF57534E),
    approvedBg: Color(0xFFE6F6EC),
    approvedFg: Color(0xFF1E7E3E),
    rejectedBg: Color(0xFFFDECEC),
    rejectedFg: Color(0xFFB42318),
    withdrawnBg: Color(0xFFECEAE6),
    withdrawnFg: Color(0xFF57534E),
    pendingBg: Color(0xFFFEF3C7),
    pendingFg: Color(0xFF92400E),
    statLostAccent: Color(0xFFC2410C),
    statFoundAccent: Color(0xFF0F766E),
    statResolvedAccent: Color(0xFF1E7E3E),
    confidenceHigh: Color(0xFF1E7E3E),
    confidenceMedium: Color(0xFFB45309),
    confidenceLow: Color(0xFF57534E),
    handoverDoneBg: Color(0xFFE6F6EC),
    handoverDoneFg: Color(0xFF1E7E3E),
    handoverPendingBg: Color(0xFFFEF3C7),
    handoverPendingFg: Color(0xFF92400E),
    categoryPlaceholderStart: secondary,
    categoryPlaceholderEnd: primary,
    categoryGradients: <String, (Color, Color)>{
      'Electronics': (secondary, Color(0xFF334155)),
      'ID Cards & Documents': (Color(0xFF9A3412), primary),
      'Books & Stationery': (Color(0xFF78350F), tertiary),
      'Wallets & Bags': (Color(0xFF1C1917), Color(0xFF57534E)),
      'Keys': (Color(0xFF0F766E), Color(0xFF14B8A6)),
      'Accessories': (Color(0xFF9A3412), tertiary),
    },
  );

  return CampusThemeDefinition(
    id: id,
    name: 'Naruto — Hidden Leaf',
    shortName: shortName,
    subtitle: 'Spirited • Warm • Focused',
    description:
        'Temporary demonstration theme with warm chakra orange, deep shinobi navy, golden amber accents, and original abstract spiral waves.',
    icon: Icons.wind_power_rounded,
    swatchColors: const <Color>[primary, secondary, tertiary, bg],
    colorScheme: colorScheme,
    scaffoldBackground: bg,
    tokens: tokens,
  );
}

/// Original abstract concentric spiral-wave motif bundled directly inside
/// the theme file — zero edits to `theme_decorations.dart` required.
class _SpiralWavePatternPainter extends CustomPainter {
  const _SpiralWavePatternPainter(this.primaryColor, this.secondaryColor);

  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final spiralPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final wavePaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final center = Offset(size.width * 0.9, size.height * 0.14);
    final spiral = Path();
    const turns = 3.2;
    const steps = 110;
    final maxRadius = math.min(size.width, size.height) * 0.34;

    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final angle = t * turns * 2 * math.pi;
      final radius = t * maxRadius;
      final px = center.dx + math.cos(angle) * radius;
      final py = center.dy + math.sin(angle) * radius;
      if (i == 0) {
        spiral.moveTo(px, py);
      } else {
        spiral.lineTo(px, py);
      }
    }
    canvas.drawPath(spiral, spiralPaint);

    // Soft sweeping horizon curves near bottom-left
    for (var band = 0; band < 3; band++) {
      final yBase = size.height * (0.86 + band * 0.045);
      final path = Path()..moveTo(0, yBase);
      path.quadraticBezierTo(
        size.width * 0.28,
        yBase - 28 + band * 6,
        size.width * 0.56,
        yBase + 6,
      );
      path.quadraticBezierTo(
        size.width * 0.8,
        yBase + 26,
        size.width,
        yBase - 14,
      );
      canvas.drawPath(path, wavePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpiralWavePatternPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
