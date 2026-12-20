import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'campus_theme_tokens.dart';

/// Polished CampusFind geometric brand mark adapted to the active theme.
///
/// Renders the theme's bundled [CampusThemeAssets.emblemAsset] when provided,
/// falling back cleanly to a themed gradient icon badge.
class CampusFindLogo extends StatelessWidget {
  const CampusFindLogo({
    super.key,
    this.size = 36,
    this.tokensOverride,
  });

  final double size;
  final CampusThemeTokens? tokensOverride;

  @override
  Widget build(BuildContext context) {
    final tokens = tokensOverride ?? CampusThemeTokens.of(context);
    final emblem = tokens.assets.emblemAsset;
    final radius = BorderRadius.circular(size * 0.28);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: tokens.brandGradient,
        borderRadius: radius,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: tokens.accentGlow,
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: emblem != null
          ? Image.asset(
              emblem,
              width: size,
              height: size,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, _, _) => Icon(
                Icons.travel_explore_rounded,
                size: size * 0.56,
                color: Colors.white,
              ),
            )
          : Icon(
              Icons.travel_explore_rounded,
              size: size * 0.56,
              color: Colors.white,
            ),
    );
  }
}

/// Subtle non-intrusive theme backdrop combining the active theme's bundled
/// background image (when configured) and geometric [patternPainterBuilder].
class ThemedBackdrop extends StatelessWidget {
  const ThemedBackdrop({
    super.key,
    required this.child,
    this.tokensOverride,
    this.intensity = 1.0,
    this.showImage = true,
  });

  final Widget child;
  final CampusThemeTokens? tokensOverride;
  final double intensity;
  final bool showImage;

  @override
  Widget build(BuildContext context) {
    final tokens = tokensOverride ?? CampusThemeTokens.of(context);
    final builder = tokens.patternPainterBuilder;
    final bgAsset = showImage ? tokens.assets.backgroundAsset : null;

    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        if (bgAsset != null)
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: (tokens.assets.backgroundOpacity * intensity).clamp(
                  0.0,
                  0.35,
                ),
                child: Image.asset(
                  bgAsset,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        if (builder != null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: builder(
                  tokens.patternColor.withValues(
                    alpha: (tokens.patternColor.a * intensity).clamp(0.0, 1.0),
                  ),
                  tokens.patternSecondaryColor.withValues(
                    alpha: (tokens.patternSecondaryColor.a * intensity).clamp(
                      0.0,
                      1.0,
                    ),
                  ),
                ),
              ),
            ),
          ),
        child,
      ],
    );
  }
}

/// Reusable themed hero artwork surface with a readability scrim.
class ThemeHeroSurface extends StatelessWidget {
  const ThemeHeroSurface({
    super.key,
    required this.child,
    this.tokensOverride,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding = const EdgeInsets.all(20),
    this.border,
    this.boxShadow,
    this.alignment = Alignment.centerRight,
    this.artworkOverride,
    this.overlayOpacityOverride,
  });

  final Widget child;
  final CampusThemeTokens? tokensOverride;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry padding;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final Alignment alignment;
  final String? artworkOverride;
  final double? overlayOpacityOverride;

  @override
  Widget build(BuildContext context) {
    final tokens = tokensOverride ?? CampusThemeTokens.of(context);
    final artPath = artworkOverride ?? tokens.assets.heroAsset;
    final overlay = overlayOpacityOverride ?? tokens.assets.heroOverlayOpacity;

    return Container(
      decoration: BoxDecoration(
        gradient: tokens.heroGradient,
        borderRadius: borderRadius,
        border: border,
        boxShadow: boxShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          if (artPath != null)
            Positioned.fill(
              child: Image.asset(
                artPath,
                fit: BoxFit.cover,
                alignment: alignment,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          if (artPath != null)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: <Color>[
                      Colors.black.withValues(
                        alpha: (overlay + 0.32).clamp(0.0, 0.72),
                      ),
                      Colors.black.withValues(
                        alpha: (overlay * 0.95).clamp(0.0, 0.42),
                      ),
                      Colors.black.withValues(
                        alpha: (overlay * 0.22).clamp(0.0, 0.18),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (artPath == null && tokens.patternPainterBuilder != null)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: tokens.patternPainterBuilder!(
                    Colors.white.withValues(alpha: 0.12),
                    Colors.white.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Abstract radial geometric web motif (Web Slinger).
class WebPatternPainter extends CustomPainter {
  const WebPatternPainter(this.primaryColor, this.secondaryColor);

  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final linePaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final accentPaint = Paint()
      ..color = secondaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final origin = Offset(size.width * 0.96, -size.height * 0.04);
    final maxRadius = math.max(size.width, size.height) * 0.62;
    const rays = 8;

    for (var i = 0; i <= rays; i++) {
      final angle = math.pi * 0.55 + (i / rays) * (math.pi * 0.52);
      final end = Offset(
        origin.dx + math.cos(angle) * maxRadius,
        origin.dy + math.sin(angle) * maxRadius,
      );
      canvas.drawLine(origin, end, i.isEven ? linePaint : accentPaint);
    }

    for (var ring = 1; ring <= 5; ring++) {
      final r = maxRadius * (ring / 5.5);
      final rect = Rect.fromCircle(center: origin, radius: r);
      canvas.drawArc(rect, math.pi * 0.52, math.pi * 0.56, false, linePaint);
    }

    final bl = Offset(-size.width * 0.05, size.height * 1.02);
    for (var ring = 1; ring <= 3; ring++) {
      final r = math.min(size.width, size.height) * (ring * 0.14);
      canvas.drawArc(
        Rect.fromCircle(center: bl, radius: r),
        -math.pi * 0.5,
        math.pi * 0.55,
        false,
        accentPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WebPatternPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}

/// Dramatic citadel energy-beam & beveled metallic framing motif (Doomsday).
class HexGridPatternPainter extends CustomPainter {
  const HexGridPatternPainter(this.primaryColor, this.secondaryColor);

  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Angled volumetric crimson energy beams sweeping across upper-right & lower-left
    final beamPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: <Color>[
          secondaryColor.withValues(alpha: (secondaryColor.a * 1.4).clamp(0, 0.45)),
          secondaryColor.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);

    final beam1 = Path()
      ..moveTo(size.width * 0.68, 0)
      ..lineTo(size.width * 0.84, 0)
      ..lineTo(size.width * 0.52, size.height)
      ..lineTo(size.width * 0.40, size.height)
      ..close();
    canvas.drawPath(beam1, beamPaint);

    final beam2 = Path()
      ..moveTo(size.width * 0.88, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.76, size.height * 0.72)
      ..lineTo(size.width * 0.68, size.height * 0.72)
      ..close();
    canvas.drawPath(beam2, beamPaint);

    // Sharp beveled metallic gold corner HUD framing
    final goldPen = Paint()
      ..color = primaryColor.withValues(alpha: (primaryColor.a * 1.7).clamp(0, 0.55))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final corner = math.min(size.width, size.height) * 0.085;
    final tl = Path()
      ..moveTo(18, 18 + corner)
      ..lineTo(18, 30)
      ..lineTo(30, 18)
      ..lineTo(18 + corner, 18);
    final br = Path()
      ..moveTo(size.width - 18, size.height - 18 - corner)
      ..lineTo(size.width - 18, size.height - 30)
      ..lineTo(size.width - 30, size.height - 18)
      ..lineTo(size.width - 18 - corner, size.height - 18);
    canvas.drawPath(tl, goldPen);
    canvas.drawPath(br, goldPen);

    // Subtle glowing portal node cluster near top-right corner
    final nodeCenter = Offset(size.width * 0.88, size.height * 0.16);
    for (final r in <double>[28, 48, 72]) {
      final path = Path();
      for (var k = 0; k < 6; k++) {
        final angle = (math.pi / 3) * k - math.pi / 6;
        final px = nodeCenter.dx + r * math.cos(angle);
        final py = nodeCenter.dy + r * math.sin(angle);
        if (k == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = primaryColor.withValues(alpha: (primaryColor.a * 1.2).clamp(0, 0.4))
          ..style = PaintingStyle.stroke
          ..strokeWidth = r == 48 ? 1.5 : 0.9,
      );
    }

    // Subtle radial crimson vignette glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          secondaryColor.withValues(alpha: (secondaryColor.a * 1.3).clamp(0, 0.35)),
          secondaryColor.withValues(alpha: 0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: nodeCenter,
          radius: math.max(size.width, size.height) * 0.46,
        ),
      );
    canvas.drawRect(Offset.zero & size, glowPaint);
  }

  @override
  bool shouldRepaint(covariant HexGridPatternPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}

/// Abstract minimalist city skyline motif with horizon accent (Dark Knight).
class SkylinePatternPainter extends CustomPainter {
  const SkylinePatternPainter(this.primaryColor, this.secondaryColor);

  final Color primaryColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final baseY = size.height;
    final fillPaint = Paint()
      ..color = secondaryColor.withValues(alpha: secondaryColor.a * 0.45)
      ..style = PaintingStyle.fill;

    final horizonPaint = Paint()
      ..color = primaryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    const bars = <double>[
      0.08,
      0.16,
      0.11,
      0.22,
      0.14,
      0.27,
      0.12,
      0.19,
      0.09,
      0.24,
      0.15,
      0.20,
      0.10,
      0.18,
    ];
    final maxH = math.min(size.height * 0.22, 130.0);
    final segW = size.width / bars.length;

    final path = Path()..moveTo(0, baseY);
    for (var i = 0; i < bars.length; i++) {
      final h = maxH * (bars[i] / 0.27);
      final x = i * segW;
      path.lineTo(x, baseY - h);
      path.lineTo(x + segW * 0.88, baseY - h);
      path.lineTo(x + segW * 0.88, baseY - h * 0.45);
      path.lineTo(x + segW, baseY - h * 0.45);
    }
    path.lineTo(size.width, baseY);
    path.close();
    canvas.drawPath(path, fillPaint);

    canvas.drawLine(
      Offset(size.width * 0.62, size.height * 0.14),
      Offset(size.width, size.height * 0.14),
      horizonPaint,
    );
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          primaryColor,
          primaryColor.withValues(alpha: 0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.1),
          radius: math.max(size.width, size.height) * 0.3,
        ),
      );
    canvas.drawRect(Offset.zero & size, glowPaint);
  }

  @override
  bool shouldRepaint(covariant SkylinePatternPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.secondaryColor != secondaryColor;
  }
}
