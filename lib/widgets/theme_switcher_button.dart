import 'package:flutter/material.dart';

import '../theme/campus_theme_definition.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_controller.dart';
import '../theme/theme_decorations.dart';
import '../theme/theme_registry.dart';

/// Compact dropdown theme switcher anchored to the palette icon.
///
/// Generates all menu entries dynamically from [ThemeController.availableThemes]
/// (falling back to [ThemeRegistry.themes]), so newly registered themes appear
/// automatically with zero widget changes. Selecting a theme applies it
/// immediately without navigating to a separate page.
class ThemeSwitcherButton extends StatelessWidget {
  const ThemeSwitcherButton({
    super.key,
    this.controller,
    this.iconSize,
    this.compact = false,
    this.outlined = false,
  });

  /// Optional explicit controller (used in standalone widget tests).
  final ThemeController? controller;
  final double? iconSize;
  final bool compact;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final resolvedController = controller ?? ThemeScope.maybeOf(context);
    final tokens = CampusThemeTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    final List<CampusThemeDefinition> themes =
        resolvedController?.availableThemes ?? ThemeRegistry.themes;
    final String activeId =
        resolvedController?.activeThemeId ?? tokens.themeId;

    final iconWidget = Icon(
      Icons.palette_outlined,
      size: iconSize ?? (compact ? 20 : 22),
    );

    final trigger = outlined
        ? Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow.withValues(alpha: 0.9),
              shape: BoxShape.circle,
              border: Border.all(color: tokens.subtleBorder),
            ),
            child: Center(child: iconWidget),
          )
        : Padding(
            padding: EdgeInsets.all(compact ? 6 : 8),
            child: iconWidget,
          );

    return PopupMenuButton<String>(
      tooltip: 'Switch Theme (${tokens.themeShortName})',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      elevation: 8,
      constraints: const BoxConstraints(minWidth: 264, maxWidth: 310),
      color: colorScheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tokens.subtleBorder, width: 1.1),
      ),
      onSelected: (selectedId) {
        if (resolvedController != null) {
          resolvedController.setTheme(selectedId);
        }
      },
      itemBuilder: (menuContext) {
        final menuTheme = Theme.of(menuContext);
        final menuScheme = menuTheme.colorScheme;
        final menuTokens = CampusThemeTokens.of(menuContext);

        return <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
            enabled: false,
            height: 30,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.palette_outlined,
                  size: 14,
                  color: menuScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'APPEARANCE',
                  style: menuTheme.textTheme.labelSmall?.copyWith(
                    color: menuScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(height: 1),
          ...themes.map((definition) {
            final isActive = definition.id == activeId;
            return PopupMenuItem<String>(
              value: definition.id,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? menuScheme.primaryContainer.withValues(alpha: 0.65)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isActive
                      ? Border.all(
                          color: menuScheme.primary.withValues(alpha: 0.35),
                        )
                      : null,
                ),
                child: Row(
                  children: <Widget>[
                    // Mini theme indicator (bundled emblem + gradient border)
                    CampusFindLogo(
                      size: 26,
                      tokensOverride: definition.tokens,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        definition.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: menuTheme.textTheme.bodyMedium?.copyWith(
                          color: isActive
                              ? menuScheme.onPrimaryContainer
                              : menuScheme.onSurface,
                          fontWeight: isActive
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (isActive)
                      Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: menuScheme.primary,
                      )
                    else
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: definition.colorScheme.primary,
                          border: Border.all(
                            color: menuTokens.subtleBorder,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ];
      },
      child: trigger,
    );
  }
}
