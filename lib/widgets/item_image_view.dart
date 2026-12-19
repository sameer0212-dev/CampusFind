import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/lost_found_item.dart';
import 'item_badges.dart';

/// Renders an item's image strictly from a safe client-compressed
/// `data:image/(jpeg|png|webp);base64,...` URI, or a styled category gradient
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
  });

  final String? imageUrl;
  final String category;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final BoxFit fit;
  final bool compact;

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
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _buildCategoryFallback(context),
      ),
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
    final colorScheme = Theme.of(context).colorScheme;
    final (Color startColor, Color endColor) = _gradientForCategory(
      category,
      colorScheme,
    );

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
            color: colorScheme.outlineVariant.withValues(alpha: 0.7),
          ),
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: compact ? -12 : -24,
              top: compact ? -12 : -24,
              child: Container(
                width: compact ? 48 : 110,
                height: compact ? 48 : 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.14),
                ),
              ),
            ),
            if (!compact)
              Positioned(
                left: -20,
                bottom: -28,
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.09),
                  ),
                ),
              ),
            Center(
              child: compact
                  ? Icon(
                      iconForItemCategory(category),
                      size: 30,
                      color: Colors.white.withValues(alpha: 0.94),
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            iconForItemCategory(category),
                            size: 34,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          category,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.95),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.2,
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

  static (Color, Color) _gradientForCategory(
    String category,
    ColorScheme colorScheme,
  ) {
    return switch (category) {
      'Electronics' => (const Color(0xFF0B2545), const Color(0xFF2563EB)),
      'ID Cards & Documents' => (
        const Color(0xFF1E3A5F),
        const Color(0xFF0EA5E9),
      ),
      'Books & Stationery' => (
        const Color(0xFF312E81),
        const Color(0xFF4F46E5),
      ),
      'Wallets & Bags' => (const Color(0xFF0F172A), const Color(0xFF334155)),
      'Keys' => (const Color(0xFF134E4A), const Color(0xFF0D9488)),
      'Accessories' => (const Color(0xFF3B0764), const Color(0xFF7C3AED)),
      _ => (const Color(0xFF0B2545), colorScheme.primary),
    };
  }
}
