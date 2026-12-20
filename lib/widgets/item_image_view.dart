import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/lost_found_item.dart';
import '../theme/campus_theme_tokens.dart';
import 'item_badges.dart';

/// Renders an item's image strictly from a safe client-compressed
/// `data:image/(jpeg|png|webp);base64,...` URI, or a themed category gradient
/// banner when no valid embedded image is available.
///
/// Arbitrary external network URLs are intentionally blocked to prevent
/// viewer IP tracking and untrusted remote content loading.
class ItemImageView extends StatelessWidget {
  const ItemImageView({
    super.key,
    required this.imageUrl,
    required this.category,
    this.width,
    this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.fit = BoxFit.cover,
    this.compact = false,
    this.blurSensitive = false,
    this.blurLabel = 'Sensitive Info Hidden',
  });

  final String? imageUrl;
  final String category;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final BoxFit fit;
  final bool compact;
  final bool blurSensitive;
  final String blurLabel;

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _buildCategoryFallback(context);
    }

    if (!LostFoundItem.isAllowedImageDataUri(trimmed)) {
      return _buildCategoryFallback(context);
    }

    final bytes = _decodeDataUri(trimmed);
    if (bytes == null) {
      return _buildCategoryFallback(context);
    }
    final imageWidget = Image.memory(
      bytes,
      width: width,
      height: height,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _buildCategoryFallback(context),
    );

    return ClipRRect(
      borderRadius: borderRadius,
      child: blurSensitive
          ? Stack(
              fit: StackFit.passthrough,
              children: <Widget>[
                ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                  child: imageWidget,
                ),
                Positioned.fill(
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.25),
                    alignment: Alignment.center,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.lock_outline_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            blurLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            )
          : imageWidget,
    );
  }

  Uint8List? _decodeDataUri(String dataUri) {
    final commaIndex = dataUri.indexOf(',');
    if (commaIndex == -1 || commaIndex >= dataUri.length - 1) {
      return null;
    }
    try {
      return base64Decode(dataUri.substring(commaIndex + 1));
    } catch (_) {
      return null;
    }
  }

  Widget _buildCategoryFallback(BuildContext context) {
    final tokens = CampusThemeTokens.of(context);
    final (Color startColor, Color endColor) = tokens.gradientForCategory(
      category,
    );
    final cardArt = tokens.assets.effectiveCardArtwork;
    final patternBuilder = tokens.patternPainterBuilder;

    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: width,
        height: height ?? (compact ? 84 : 170),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[startColor, endColor],
          ),
          borderRadius: borderRadius,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
          ),
        ),
        child: Stack(
          children: <Widget>[
            if (cardArt != null)
              Positioned.fill(
                child: Image.asset(
                  cardArt,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      startColor.withValues(alpha: cardArt != null ? 0.72 : 1.0),
                      endColor.withValues(alpha: cardArt != null ? 0.44 : 1.0),
                    ],
                  ),
                ),
              ),
            ),
            if (patternBuilder != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: patternBuilder(
                      Colors.white.withValues(alpha: 0.18),
                      Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            Center(
              child: compact
                  ? Icon(
                      iconForItemCategory(category),
                      size: 30,
                      color: Colors.white.withValues(alpha: 0.96),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.28),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.42),
                            ),
                          ),
                          child: Icon(
                            iconForItemCategory(category),
                            size: 30,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.34),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            category,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
