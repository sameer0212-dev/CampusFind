import 'campus_theme_definition.dart';
import 'campus_theme_tokens.dart';
import 'themes/dark_knight_theme.dart';
import 'themes/doomsday_theme.dart';
import 'themes/naruto_theme.dart';
import 'themes/web_slinger_theme.dart';

/// Centralized registry of all CampusFind Theme Studio themes.
///
/// To add a new theme, create a [CampusThemeDefinition] under `lib/theme/themes/`
/// and add it to [themes] below. No switches, enums, or screens need edits.
class ThemeRegistry {
  const ThemeRegistry._();

  /// Ordered list of all available themes displayed in Theme Studio.
  ///
  /// The first entry serves as the default theme.
  static final List<CampusThemeDefinition> themes =
      List<CampusThemeDefinition>.unmodifiable(<CampusThemeDefinition>[
        webSlingerTheme,
        doomsdayTheme,
        darkKnightTheme,
        narutoTheme, // Temporary demonstration theme — remove this line to unregister.
      ]);

  /// Default fallback theme used when no valid preference is stored.
  static CampusThemeDefinition get defaultTheme => themes.first;

  /// Resolves a theme by its persistent [id], falling back to [defaultTheme]
  /// (or the first entry of [availableThemes] if a custom list is supplied).
  static CampusThemeDefinition findById(
    String? id, {
    List<CampusThemeDefinition>? availableThemes,
  }) {
    final source = availableThemes ?? themes;
    assert(source.isNotEmpty, 'ThemeRegistry requires at least one theme.');
    if (id != null) {
      for (final theme in source) {
        if (theme.id == id) {
          return theme;
        }
      }
    }
    return source.first;
  }

  /// Ensures standalone widget fallbacks use the registered default theme tokens.
  static void installFallbackTokens() {
    CampusThemeTokens.setDefaultFallback(defaultTheme.tokens);
  }
}
