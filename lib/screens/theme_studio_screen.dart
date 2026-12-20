import 'package:flutter/material.dart';

import '../theme/app_themes.dart';
import '../theme/campus_theme_definition.dart';
import '../theme/campus_theme_tokens.dart';
import '../theme/theme_controller.dart';
import '../theme/theme_decorations.dart';
import '../theme/theme_registry.dart';

/// Opens the CampusFind Theme Studio screen.
Future<void> openThemeStudio(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => const ThemeStudioScreen(),
    ),
  );
}

/// Interactive theme gallery allowing users to preview and instantly switch
/// between the three CampusFind themes.
class ThemeStudioScreen extends StatelessWidget {
  const ThemeStudioScreen({super.key, this.controller});

  /// Optional explicit controller (used in standalone widget tests).
  final ThemeController? controller;

  @override
  Widget build(BuildContext context) {
    final resolvedController = controller ?? ThemeScope.maybeOf(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = CampusThemeTokens.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Theme Studio'),
      ),
      body: ThemedBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 36),
                children: <Widget>[
                  ThemeHeroSurface(
                    padding: const EdgeInsets.all(22),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.16),
                    ),
                    boxShadow: tokens.elevatedShadow,
                    child: Row(
                      children: <Widget>[
                        const CampusFindLogo(size: 56),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'CampusFind Theme Studio',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Transform every screen, banner, emblem, illustration, and AI panel instantly. Your selection is saved privately on this device.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (resolvedController == null)
                    _buildThemeGrid(
                      context,
                      themes: ThemeRegistry.themes,
                      activeThemeId: tokens.themeId,
                      onSelect: (_) {},
                    )
                  else
                    ListenableBuilder(
                      listenable: resolvedController,
                      builder: (context, _) {
                        return _buildThemeGrid(
                          context,
                          themes: resolvedController.availableThemes,
                          activeThemeId: resolvedController.activeThemeId,
                          onSelect: (definition) async {
                            await resolvedController.setTheme(definition.id);
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Applied ${definition.shortName} theme.',
                                  ),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                          },
                        );
                      },
                    ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: tokens.subtleBorder),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'All themes use bundled original artwork and emblems with high-contrast readability across Lost, Found, Open, Claimed, and Resolved badges.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeGrid(
    BuildContext context, {
    required List<CampusThemeDefinition> themes,
    required String activeThemeId,
    required ValueChanged<CampusThemeDefinition> onSelect,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 940 ? 3 : (width >= 640 ? 2 : 1);
        const spacing = 16.0;
        final itemWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: themes.map((definition) {
            return SizedBox(
              width: itemWidth,
              child: _ThemePreviewCard(
                definition: definition,
                isActive: definition.id == activeThemeId,
                onSelect: () => onSelect(definition),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _ThemePreviewCard extends StatefulWidget {
  const _ThemePreviewCard({
    required this.definition,
    required this.isActive,
    required this.onSelect,
  });

  final CampusThemeDefinition definition;
  final bool isActive;
  final VoidCallback onSelect;

  @override
  State<_ThemePreviewCard> createState() => _ThemePreviewCardState();
}

class _ThemePreviewCardState extends State<_ThemePreviewCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final activeTheme = Theme.of(context);
    final activeScheme = activeTheme.colorScheme;
    final activeTokens = CampusThemeTokens.of(context);
    final definition = widget.definition;
    final previewData = AppThemes.compose(definition);
    final previewTokens = definition.tokens;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final borderColor = widget.isActive
        ? activeScheme.primary
        : (_isHovered ? activeTokens.cardHoverBorder : activeTokens.subtleBorder);

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: activeScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: borderColor,
            width: widget.isActive ? 2.2 : 1.1,
          ),
          boxShadow: (widget.isActive || _isHovered)
              ? activeTokens.elevatedShadow
              : const <BoxShadow>[],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onSelect,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Miniature live UI preview canvas
                _MiniUiPreview(
                  previewTheme: previewData,
                  previewTokens: previewTokens,
                  isActive: widget.isActive,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          CampusFindLogo(
                            size: 38,
                            tokensOverride: previewTokens,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  definition.name,
                                  style: activeTheme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  definition.subtitle,
                                  style: activeTheme.textTheme.labelSmall
                                      ?.copyWith(
                                        color: activeScheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Color palette swatches
                      Row(
                        children: definition.swatchColors.map((color) {
                          return Expanded(
                            child: Container(
                              height: 14,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: activeScheme.outline.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        definition.description,
                        style: activeTheme.textTheme.bodySmall?.copyWith(
                          color: activeScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: widget.isActive
                            ? FilledButton.tonalIcon(
                                onPressed: widget.onSelect,
                                icon: const Icon(
                                  Icons.check_circle_rounded,
                                  size: 18,
                                ),
                                label: const Text('Currently Active'),
                              )
                            : FilledButton(
                                onPressed: widget.onSelect,
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      previewData.colorScheme.primary,
                                  foregroundColor:
                                      previewData.colorScheme.onPrimary,
                                ),
                                child: const Text('Select Theme'),
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniUiPreview extends StatelessWidget {
  const _MiniUiPreview({
    required this.previewTheme,
    required this.previewTokens,
    required this.isActive,
  });

  final ThemeData previewTheme;
  final CampusThemeTokens previewTokens;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final cs = previewTheme.colorScheme;
    final patternBuilder = previewTokens.patternPainterBuilder;

    return Container(
      height: 174,
      decoration: BoxDecoration(
        color: previewTheme.scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(color: previewTokens.subtleBorder),
        ),
      ),
      child: Stack(
        children: <Widget>[
          if (patternBuilder != null)
            Positioned.fill(
              child: CustomPaint(
                painter: patternBuilder(
                  previewTokens.patternColor,
                  previewTokens.patternSecondaryColor,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Mini nav bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: previewTokens.navBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: previewTokens.subtleBorder),
                  ),
                  child: Row(
                    children: <Widget>[
                      CampusFindLogo(size: 16, tokensOverride: previewTokens),
                      const SizedBox(width: 6),
                      Container(
                        width: 48,
                        height: 6,
                        decoration: BoxDecoration(
                          color: cs.onSurface.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 24,
                        height: 10,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Mini hero bar showcasing the theme's bundled artwork
                ThemeHeroSurface(
                  tokensOverride: previewTokens,
                  artworkOverride: previewTokens.assets.effectivePreviewArtwork,
                  borderRadius: BorderRadius.circular(9),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 62,
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.28),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.28),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // Mini item cards row
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: cs.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: previewTokens.selectedCardBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Container(
                                height: 18,
                                decoration: BoxDecoration(
                                  gradient: previewTokens.brandGradient,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: 54,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: cs.onSurface.withValues(alpha: 0.8),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 32,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: previewTokens.lostBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            gradient: previewTokens.aiSurfaceGradient,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: previewTokens.aiBorderColor,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 11,
                                    color: previewTokens.aiAccentColor,
                                  ),
                                  const SizedBox(width: 3),
                                  Container(
                                    width: 34,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: previewTokens.aiAccentColor,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  color: previewTokens.confidenceHigh
                                      .withValues(alpha: 0.75),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Container(
                                width: 42,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: previewTokens.foundBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (isActive)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primary,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.28),
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.check_rounded, size: 12, color: cs.onPrimary),
                    const SizedBox(width: 3),
                    Text(
                      'ACTIVE',
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
