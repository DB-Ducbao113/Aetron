import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_aspect_selector.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_metrics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_poster_sections.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

const double _posterMaxWidth = 360.0;
const double _posterSheetInset = 16.0;

class ShareCardCanvas extends StatelessWidget {
  const ShareCardCanvas({
    super.key,
    required this.captureKey,
    required this.metrics,
    required this.theme,
    required this.aspect,
    required this.isVi,
    this.maxHeight,
  });

  final GlobalKey captureKey;
  final ShareCardMetrics metrics;
  final ShareCardTheme theme;
  final ShareCardAspect aspect;
  final bool isVi;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final palette = resolveShareCardPalette(theme);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final borderWidth = highContrast ? 1.5 : 0.5;
    final cornerRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      _posterSheetInset,
    );
    final innerRadius = math.max(0.0, cornerRadius - borderWidth);
    final frameBorderColor = highContrast
        ? colors.borderControl
        : palette.borderColor;
    final frameRadius = BorderRadius.circular(cornerRadius);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: _posterMaxWidth,
        maxHeight: maxHeight ?? double.infinity,
      ),
      child: AspectRatio(
        aspectRatio: aspect.ratio,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: frameRadius,
            border: Border.all(color: frameBorderColor, width: borderWidth),
            boxShadow: highContrast
                ? null
                : KineticTokens.shadowPanel(const Color(0xFF0F172A)),
          ),
          child: Padding(
            padding: EdgeInsets.all(borderWidth),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(innerRadius),
              child: RepaintBoundary(
                key: captureKey,
                child: _PosterSurface(
                  metrics: metrics,
                  palette: palette,
                  aspect: aspect,
                  isVi: isVi,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PosterSurface extends StatelessWidget {
  const _PosterSurface({
    required this.metrics,
    required this.palette,
    required this.aspect,
    required this.isVi,
  });

  final ShareCardMetrics metrics;
  final ShareCardPalette palette;
  final ShareCardAspect aspect;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final compact = aspect == ShareCardAspect.square;
    final horizontalPad = compact ? 20.0 : 24.0;
    final verticalPad = compact ? 18.0 : 24.0;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1.0,
      maxScaleFactor: 1.15,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: palette.bgColors,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final invalidBounds =
                !constraints.hasBoundedWidth ||
                constraints.maxWidth <= 0 ||
                !constraints.hasBoundedHeight ||
                constraints.maxHeight <= 0;
            if (invalidBounds) {
              return const SizedBox.shrink();
            }
            return Stack(
              fit: StackFit.expand,
              children: [
                SharePosterDecorations(palette: palette),
                Positioned.fill(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: constraints.maxWidth,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPad,
                            vertical: verticalPad,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SharePosterTopRow(
                                dateDisplay: metrics.dateDisplay,
                                palette: palette,
                                platform: platform,
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: compact ? 12.0 : 18.0,
                                ),
                                child: SharePosterHeroAndStats(
                                  metrics: metrics,
                                  palette: palette,
                                  platform: platform,
                                  isVi: isVi,
                                  compact: compact,
                                ),
                              ),
                              SharePosterWatermark(
                                palette: palette,
                                isVi: isVi,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
