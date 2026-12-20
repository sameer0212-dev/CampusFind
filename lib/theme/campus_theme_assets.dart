import 'package:flutter/foundation.dart';

/// Centralized bundle of theme-specific visual assets registered on a
/// [CampusThemeDefinition].
///
/// Widgets consume these paths via `CampusThemeTokens.of(context).assets`
/// without any hardcoded theme checks or runtime external image URLs.
/// Every field is optional so themes remain resilient and fall back cleanly to
/// [CampusThemeTokens.patternPainterBuilder] or icons when omitted.
@immutable
class CampusThemeAssets {
  const CampusThemeAssets({
    this.emblemAsset,
    this.heroAsset,
    this.backgroundAsset,
    this.authArtworkAsset,
    this.previewArtworkAsset,
    this.emptyStateAsset,
    this.loadingAsset,
    this.aiPanelArtworkAsset,
    this.cardAccentAsset,
    this.backgroundOpacity = 0.08,
    this.heroOverlayOpacity = 0.52,
    this.aiOverlayOpacity = 0.84,
  });

  /// Square theme emblem/crest displayed in the app logo and brand marks.
  final String? emblemAsset;

  /// Wide scenic hero artwork for dashboard banners and detail accents.
  final String? heroAsset;

  /// Subtle atmospheric background image layered behind `ThemedBackdrop`.
  final String? backgroundAsset;

  /// Header artwork for the Sign-In screen (falls back to [heroAsset]).
  final String? authArtworkAsset;

  /// Theme Studio preview card artwork (falls back to [heroAsset]).
  final String? previewArtworkAsset;

  /// Illustration displayed in empty states and no-results screens.
  final String? emptyStateAsset;

  /// Crest/artwork displayed in loading states (falls back to [emblemAsset]).
  final String? loadingAsset;

  /// Subtle artwork behind the AI Smart Matches panel.
  final String? aiPanelArtworkAsset;

  /// Optional subtle decorative image corner inside item cards.
  final String? cardAccentAsset;

  /// Opacity applied to [backgroundAsset] behind foreground content.
  final double backgroundOpacity;

  /// Dark scrim strength over [heroAsset] so white text maintains contrast.
  final double heroOverlayOpacity;

  /// Surface scrim strength over [aiPanelArtworkAsset] inside AI Smart Matches.
  final double aiOverlayOpacity;

  /// Effective artwork path for the Sign-In header.
  String? get effectiveAuthArtwork => authArtworkAsset ?? heroAsset;

  /// Effective artwork path for Theme Studio preview cards.
  String? get effectivePreviewArtwork => previewArtworkAsset ?? heroAsset;

  /// Effective artwork path for loading indicators.
  String? get effectiveLoadingAsset => loadingAsset ?? emblemAsset;

  /// Effective artwork path for the AI Smart Matches card.
  String? get effectiveAiPanelArtwork =>
      aiPanelArtworkAsset ?? backgroundAsset ?? heroAsset;

  /// Effective artwork path for empty state illustrations.
  String? get effectiveEmptyStateAsset => emptyStateAsset ?? emblemAsset;

  /// Effective subtle artwork displayed inside item cards without photos.
  String? get effectiveCardArtwork => cardAccentAsset ?? heroAsset;
}
