import 'package:flutter/material.dart';

import 'campus_theme_assets.dart';

/// Builds a theme-specific abstract background [CustomPainter].
typedef ThemePatternBuilder = CustomPainter Function(
  Color primaryColor,
  Color secondaryColor,
);

/// Centralized semantic & visual design tokens exposed via [ThemeExtension].
///
/// Widgets should read [CampusThemeTokens.of(context)] instead of hardcoding
/// colors or switching on theme IDs, so newly registered themes automatically
/// propagate everywhere with zero widget changes.
@immutable
class CampusThemeTokens extends ThemeExtension<CampusThemeTokens> {
  const CampusThemeTokens({
    required this.themeId,
    required this.themeShortName,
    required this.brandGradient,
    required this.heroGradient,
    required this.aiSurfaceGradient,
    required this.aiBorderColor,
    required this.aiAccentColor,
    required this.navBackground,
    required this.subtleBorder,
    required this.cardHoverBorder,
    required this.selectedCardBorder,
    required this.selectedCardTint,
    required this.accentGlow,
    required this.patternColor,
    required this.patternSecondaryColor,
    required this.cardRadius,
    required this.elevatedShadow,
    required this.lostBg,
    required this.lostFg,
    required this.foundBg,
    required this.foundFg,
    required this.openBg,
    required this.openFg,
    required this.claimedBg,
    required this.claimedFg,
    required this.resolvedBg,
    required this.resolvedFg,
    required this.archivedBg,
    required this.archivedFg,
    required this.approvedBg,
    required this.approvedFg,
    required this.rejectedBg,
    required this.rejectedFg,
    required this.withdrawnBg,
    required this.withdrawnFg,
    required this.pendingBg,
    required this.pendingFg,
    required this.statLostAccent,
    required this.statFoundAccent,
    required this.statResolvedAccent,
    required this.confidenceHigh,
    required this.confidenceMedium,
    required this.confidenceLow,
    required this.handoverDoneBg,
    required this.handoverDoneFg,
    required this.handoverPendingBg,
    required this.handoverPendingFg,
    required this.categoryPlaceholderStart,
    required this.categoryPlaceholderEnd,
    this.categoryGradients = const <String, (Color, Color)>{},
    this.patternPainterBuilder,
    this.assets = const CampusThemeAssets(),
  });

  final String themeId;
  final String themeShortName;
  final LinearGradient brandGradient;
  final LinearGradient heroGradient;
  final LinearGradient aiSurfaceGradient;
  final Color aiBorderColor;
  final Color aiAccentColor;
  final Color navBackground;
  final Color subtleBorder;
  final Color cardHoverBorder;
  final Color selectedCardBorder;
  final Color selectedCardTint;
  final Color accentGlow;
  final Color patternColor;
  final Color patternSecondaryColor;
  final double cardRadius;
  final List<BoxShadow> elevatedShadow;

  final Color lostBg;
  final Color lostFg;
  final Color foundBg;
  final Color foundFg;
  final Color openBg;
  final Color openFg;
  final Color claimedBg;
  final Color claimedFg;
  final Color resolvedBg;
  final Color resolvedFg;
  final Color archivedBg;
  final Color archivedFg;

  final Color approvedBg;
  final Color approvedFg;
  final Color rejectedBg;
  final Color rejectedFg;
  final Color withdrawnBg;
  final Color withdrawnFg;
  final Color pendingBg;
  final Color pendingFg;

  final Color statLostAccent;
  final Color statFoundAccent;
  final Color statResolvedAccent;

  final Color confidenceHigh;
  final Color confidenceMedium;
  final Color confidenceLow;

  final Color handoverDoneBg;
  final Color handoverDoneFg;
  final Color handoverPendingBg;
  final Color handoverPendingFg;

  final Color categoryPlaceholderStart;
  final Color categoryPlaceholderEnd;
  final Map<String, (Color, Color)> categoryGradients;
  final ThemePatternBuilder? patternPainterBuilder;
  final CampusThemeAssets assets;

  static CampusThemeTokens? _defaultFallback;

  /// Configures the fallback tokens used when [of] is called without a
  /// registered [CampusThemeTokens] extension in the widget tree.
  static void setDefaultFallback(CampusThemeTokens tokens) {
    _defaultFallback = tokens;
  }

  /// Safe lookup that falls back to the configured default theme tokens when a
  /// standalone widget test wraps a screen in a plain [MaterialApp].
  static CampusThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<CampusThemeTokens>() ??
        _defaultFallback ??
        _minimalFallback;
  }

  static const CampusThemeTokens _minimalFallback = CampusThemeTokens(
    themeId: 'web_slinger',
    themeShortName: 'Web Slinger',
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
    subtleBorder: Color(0xFFD6E0F0),
    cardHoverBorder: Color(0xFF2589FF),
    selectedCardBorder: Color(0xFFC81E2B),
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
    openFg: Color(0xFF14357A),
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
    statLostAccent: Color(0xFFC81E2B),
    statFoundAccent: Color(0xFF2589FF),
    statResolvedAccent: Color(0xFF1E7E3E),
    confidenceHigh: Color(0xFF1E7E3E),
    confidenceMedium: Color(0xFFB54708),
    confidenceLow: Color(0xFF475569),
    handoverDoneBg: Color(0xFFE6F6EC),
    handoverDoneFg: Color(0xFF1E7E3E),
    handoverPendingBg: Color(0xFFFFF4E0),
    handoverPendingFg: Color(0xFFB54708),
    categoryPlaceholderStart: Color(0xFF14357A),
    categoryPlaceholderEnd: Color(0xFFC81E2B),
  );

  /// Returns the theme-defined gradient pair for a category fallback card.
  (Color, Color) gradientForCategory(String category) {
    return categoryGradients[category] ??
        (categoryPlaceholderStart, categoryPlaceholderEnd);
  }

  @override
  CampusThemeTokens copyWith({
    String? themeId,
    String? themeShortName,
    LinearGradient? brandGradient,
    LinearGradient? heroGradient,
    LinearGradient? aiSurfaceGradient,
    Color? aiBorderColor,
    Color? aiAccentColor,
    Color? navBackground,
    Color? subtleBorder,
    Color? cardHoverBorder,
    Color? selectedCardBorder,
    Color? selectedCardTint,
    Color? accentGlow,
    Color? patternColor,
    Color? patternSecondaryColor,
    double? cardRadius,
    List<BoxShadow>? elevatedShadow,
    Color? lostBg,
    Color? lostFg,
    Color? foundBg,
    Color? foundFg,
    Color? openBg,
    Color? openFg,
    Color? claimedBg,
    Color? claimedFg,
    Color? resolvedBg,
    Color? resolvedFg,
    Color? archivedBg,
    Color? archivedFg,
    Color? approvedBg,
    Color? approvedFg,
    Color? rejectedBg,
    Color? rejectedFg,
    Color? withdrawnBg,
    Color? withdrawnFg,
    Color? pendingBg,
    Color? pendingFg,
    Color? statLostAccent,
    Color? statFoundAccent,
    Color? statResolvedAccent,
    Color? confidenceHigh,
    Color? confidenceMedium,
    Color? confidenceLow,
    Color? handoverDoneBg,
    Color? handoverDoneFg,
    Color? handoverPendingBg,
    Color? handoverPendingFg,
    Color? categoryPlaceholderStart,
    Color? categoryPlaceholderEnd,
    Map<String, (Color, Color)>? categoryGradients,
    ThemePatternBuilder? patternPainterBuilder,
    CampusThemeAssets? assets,
  }) {
    return CampusThemeTokens(
      themeId: themeId ?? this.themeId,
      themeShortName: themeShortName ?? this.themeShortName,
      brandGradient: brandGradient ?? this.brandGradient,
      heroGradient: heroGradient ?? this.heroGradient,
      aiSurfaceGradient: aiSurfaceGradient ?? this.aiSurfaceGradient,
      aiBorderColor: aiBorderColor ?? this.aiBorderColor,
      aiAccentColor: aiAccentColor ?? this.aiAccentColor,
      navBackground: navBackground ?? this.navBackground,
      subtleBorder: subtleBorder ?? this.subtleBorder,
      cardHoverBorder: cardHoverBorder ?? this.cardHoverBorder,
      selectedCardBorder: selectedCardBorder ?? this.selectedCardBorder,
      selectedCardTint: selectedCardTint ?? this.selectedCardTint,
      accentGlow: accentGlow ?? this.accentGlow,
      patternColor: patternColor ?? this.patternColor,
      patternSecondaryColor:
          patternSecondaryColor ?? this.patternSecondaryColor,
      cardRadius: cardRadius ?? this.cardRadius,
      elevatedShadow: elevatedShadow ?? this.elevatedShadow,
      lostBg: lostBg ?? this.lostBg,
      lostFg: lostFg ?? this.lostFg,
      foundBg: foundBg ?? this.foundBg,
      foundFg: foundFg ?? this.foundFg,
      openBg: openBg ?? this.openBg,
      openFg: openFg ?? this.openFg,
      claimedBg: claimedBg ?? this.claimedBg,
      claimedFg: claimedFg ?? this.claimedFg,
      resolvedBg: resolvedBg ?? this.resolvedBg,
      resolvedFg: resolvedFg ?? this.resolvedFg,
      archivedBg: archivedBg ?? this.archivedBg,
      archivedFg: archivedFg ?? this.archivedFg,
      approvedBg: approvedBg ?? this.approvedBg,
      approvedFg: approvedFg ?? this.approvedFg,
      rejectedBg: rejectedBg ?? this.rejectedBg,
      rejectedFg: rejectedFg ?? this.rejectedFg,
      withdrawnBg: withdrawnBg ?? this.withdrawnBg,
      withdrawnFg: withdrawnFg ?? this.withdrawnFg,
      pendingBg: pendingBg ?? this.pendingBg,
      pendingFg: pendingFg ?? this.pendingFg,
      statLostAccent: statLostAccent ?? this.statLostAccent,
      statFoundAccent: statFoundAccent ?? this.statFoundAccent,
      statResolvedAccent: statResolvedAccent ?? this.statResolvedAccent,
      confidenceHigh: confidenceHigh ?? this.confidenceHigh,
      confidenceMedium: confidenceMedium ?? this.confidenceMedium,
      confidenceLow: confidenceLow ?? this.confidenceLow,
      handoverDoneBg: handoverDoneBg ?? this.handoverDoneBg,
      handoverDoneFg: handoverDoneFg ?? this.handoverDoneFg,
      handoverPendingBg: handoverPendingBg ?? this.handoverPendingBg,
      handoverPendingFg: handoverPendingFg ?? this.handoverPendingFg,
      categoryPlaceholderStart:
          categoryPlaceholderStart ?? this.categoryPlaceholderStart,
      categoryPlaceholderEnd:
          categoryPlaceholderEnd ?? this.categoryPlaceholderEnd,
      categoryGradients: categoryGradients ?? this.categoryGradients,
      patternPainterBuilder:
          patternPainterBuilder ?? this.patternPainterBuilder,
      assets: assets ?? this.assets,
    );
  }

  @override
  CampusThemeTokens lerp(ThemeExtension<CampusThemeTokens>? other, double t) {
    if (other is! CampusThemeTokens) return this;
    return CampusThemeTokens(
      themeId: t < 0.5 ? themeId : other.themeId,
      themeShortName: t < 0.5 ? themeShortName : other.themeShortName,
      brandGradient: LinearGradient.lerp(
        brandGradient,
        other.brandGradient,
        t,
      )!,
      heroGradient: LinearGradient.lerp(heroGradient, other.heroGradient, t)!,
      aiSurfaceGradient: LinearGradient.lerp(
        aiSurfaceGradient,
        other.aiSurfaceGradient,
        t,
      )!,
      aiBorderColor: Color.lerp(aiBorderColor, other.aiBorderColor, t)!,
      aiAccentColor: Color.lerp(aiAccentColor, other.aiAccentColor, t)!,
      navBackground: Color.lerp(navBackground, other.navBackground, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      cardHoverBorder: Color.lerp(cardHoverBorder, other.cardHoverBorder, t)!,
      selectedCardBorder: Color.lerp(
        selectedCardBorder,
        other.selectedCardBorder,
        t,
      )!,
      selectedCardTint: Color.lerp(
        selectedCardTint,
        other.selectedCardTint,
        t,
      )!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      patternColor: Color.lerp(patternColor, other.patternColor, t)!,
      patternSecondaryColor: Color.lerp(
        patternSecondaryColor,
        other.patternSecondaryColor,
        t,
      )!,
      cardRadius: t < 0.5 ? cardRadius : other.cardRadius,
      elevatedShadow: t < 0.5 ? elevatedShadow : other.elevatedShadow,
      lostBg: Color.lerp(lostBg, other.lostBg, t)!,
      lostFg: Color.lerp(lostFg, other.lostFg, t)!,
      foundBg: Color.lerp(foundBg, other.foundBg, t)!,
      foundFg: Color.lerp(foundFg, other.foundFg, t)!,
      openBg: Color.lerp(openBg, other.openBg, t)!,
      openFg: Color.lerp(openFg, other.openFg, t)!,
      claimedBg: Color.lerp(claimedBg, other.claimedBg, t)!,
      claimedFg: Color.lerp(claimedFg, other.claimedFg, t)!,
      resolvedBg: Color.lerp(resolvedBg, other.resolvedBg, t)!,
      resolvedFg: Color.lerp(resolvedFg, other.resolvedFg, t)!,
      archivedBg: Color.lerp(archivedBg, other.archivedBg, t)!,
      archivedFg: Color.lerp(archivedFg, other.archivedFg, t)!,
      approvedBg: Color.lerp(approvedBg, other.approvedBg, t)!,
      approvedFg: Color.lerp(approvedFg, other.approvedFg, t)!,
      rejectedBg: Color.lerp(rejectedBg, other.rejectedBg, t)!,
      rejectedFg: Color.lerp(rejectedFg, other.rejectedFg, t)!,
      withdrawnBg: Color.lerp(withdrawnBg, other.withdrawnBg, t)!,
      withdrawnFg: Color.lerp(withdrawnFg, other.withdrawnFg, t)!,
      pendingBg: Color.lerp(pendingBg, other.pendingBg, t)!,
      pendingFg: Color.lerp(pendingFg, other.pendingFg, t)!,
      statLostAccent: Color.lerp(statLostAccent, other.statLostAccent, t)!,
      statFoundAccent: Color.lerp(statFoundAccent, other.statFoundAccent, t)!,
      statResolvedAccent: Color.lerp(
        statResolvedAccent,
        other.statResolvedAccent,
        t,
      )!,
      confidenceHigh: Color.lerp(confidenceHigh, other.confidenceHigh, t)!,
      confidenceMedium: Color.lerp(
        confidenceMedium,
        other.confidenceMedium,
        t,
      )!,
      confidenceLow: Color.lerp(confidenceLow, other.confidenceLow, t)!,
      handoverDoneBg: Color.lerp(handoverDoneBg, other.handoverDoneBg, t)!,
      handoverDoneFg: Color.lerp(handoverDoneFg, other.handoverDoneFg, t)!,
      handoverPendingBg: Color.lerp(
        handoverPendingBg,
        other.handoverPendingBg,
        t,
      )!,
      handoverPendingFg: Color.lerp(
        handoverPendingFg,
        other.handoverPendingFg,
        t,
      )!,
      categoryPlaceholderStart: Color.lerp(
        categoryPlaceholderStart,
        other.categoryPlaceholderStart,
        t,
      )!,
      categoryPlaceholderEnd: Color.lerp(
        categoryPlaceholderEnd,
        other.categoryPlaceholderEnd,
        t,
      )!,
      categoryGradients: t < 0.5 ? categoryGradients : other.categoryGradients,
      patternPainterBuilder:
          t < 0.5 ? patternPainterBuilder : other.patternPainterBuilder,
      assets: t < 0.5 ? assets : other.assets,
    );
  }
}
