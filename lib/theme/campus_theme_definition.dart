import 'package:flutter/material.dart';

import 'campus_theme_assets.dart';
import 'campus_theme_tokens.dart';

/// Complete self-contained configuration for a CampusFind Theme Studio theme.
///
/// To add a new theme, create a [CampusThemeDefinition] in `lib/theme/themes/`
/// and register it in `ThemeRegistry.themes`. No edits to Theme Studio,
/// ThemeController, AppThemes, or any screen are required.
@immutable
class CampusThemeDefinition {
  const CampusThemeDefinition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.swatchColors,
    required this.colorScheme,
    required this.scaffoldBackground,
    required this.tokens,
  });

  /// Stable unique key used for local persistence.
  final String id;

  /// Full display name shown in Theme Studio cards.
  final String name;

  /// Concise label shown in tooltips and profile summary rows.
  final String shortName;

  /// Three-word mood line shown under the theme name.
  final String subtitle;

  /// Short description shown in Theme Studio.
  final String description;

  /// Material icon representing the theme.
  final IconData icon;

  /// Palette preview swatches displayed in Theme Studio.
  final List<Color> swatchColors;

  /// Material 3 [ColorScheme] for this theme.
  final ColorScheme colorScheme;

  /// Base scaffold background color.
  final Color scaffoldBackground;

  /// Semantic design tokens, gradients, category fallbacks, assets, and pattern builder.
  final CampusThemeTokens tokens;

  /// Bundled visual assets for this theme.
  CampusThemeAssets get assets => tokens.assets;

  Brightness get brightness => colorScheme.brightness;
}
