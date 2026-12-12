import 'dart:math' as math;

import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class StoryBentoHeaderHero extends StatelessWidget {
  const StoryBentoHeaderHero({
    super.key,
    required this.metrics,
    required this.currentDistanceKm,
  });

  final StoryBentoMetrics metrics;
  final double currentDistanceKm;

  (Color, Color) _pillPalette(KineticColors colors, bool positiveTone) {
    final isDark = colors.isDark;
    if (positiveTone) {
      return (
        isDark ? const Color(0xFF102A1A) : const Color(0xFFDCFCE7),
        isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534),
      );
    }
    return (
      isDark ? const Color(0xFF2D281C) : const Color(0xFFFEF0DA),
      isDark ? const Color(0xFFEFCB82) : const Color(0xFF92400E),
    );
  }

  Widget _buildTrendGlyph(Color color, double size) {
    if (metrics.isNewBenchmark) {
      return BladeIcon(BladeIconName.star, size: size, color: color);
    }
    final pct = metrics.percentChange;
    if (pct == null || pct == 0) {
      return BladeIcon(BladeIconName.arrow, size: size, color: color);
    }
    final angle = pct > 0 ? -math.pi / 4 : math.pi / 4;
    return Transform.rotate(
      angle: angle,
      child: BladeIcon(BladeIconName.arrow, size: size, color: color),
    );
  }

  Widget _buildTrendBadge(KineticColors colors, bool highContrast) {
    final pct = metrics.percentChange;
    final hasDelta = metrics.isNewBenchmark || (pct != null && pct != 0);
    final (bg, fg) = hasDelta
        ? _pillPalette(colors, metrics.isNewBenchmark || metrics.isPositive)
        : (colors.surface2, colors.textSecondary);
    return ExcludeSemantics(
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bg,
          border: highContrast ? Border.all(color: fg, width: 1.5) : null,
        ),
        child: Center(child: _buildTrendGlyph(fg, 18)),
      ),
    );
  }

  String _resolveComparisonText() {
    if (metrics.isNewBenchmark) {
      return metrics.isVi ? 'Mốc mới' : 'New benchmark';
    }
    final suffix = metrics.isVi ? 'so với trước' : 'vs prev';
    final rawPct = metrics.percentChange;
    if (rawPct != null && rawPct > 999.0) {
      return '+999%+ $suffix';
    }
    final clampedPct = rawPct?.clamp(-100.0, 999.0).toStringAsFixed(0);
    final sign = metrics.isPositive ? '+' : '';
    return '$sign$clampedPct% $suffix';
  }

  Widget _buildComparisonPill(
    KineticColors colors,
    TargetPlatform platform,
    bool highContrast,
  ) {
    final positiveTone = metrics.isNewBenchmark || metrics.isPositive;
    final (bg, fg) = _pillPalette(colors, positiveTone);
    final text = _resolveComparisonText();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: highContrast ? Border.all(color: fg, width: 1.5) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTrendGlyph(fg, 13),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: KineticTypography.tabular(
                KineticTypography.unitLabel.copyWith(
                  color: fg,
                  letterSpacing: 0.25,
                ),
                platform: platform,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final safeCurrentKm = sanitizeStoryKm(currentDistanceKm);
    final heroStyle = KineticTypography.tabular(
      KineticTypography.metricHero.copyWith(color: colors.textPrimary),
      platform: platform,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      metrics.eyebrow,
                      style: KineticTypography.tabular(
                        KineticTypography.cardEyebrowOf(
                          colors,
                          color: colors.textSecondary,
                        ).copyWith(
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.15,
                        ),
                        platform: platform,
                      ),
                    ),
                    const SizedBox(height: KineticTokens.spaceXXS),
                    Text(
                      metrics.headline,
                      style: KineticTypography.headlineSmall.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            _buildTrendBadge(colors, highContrast),
          ],
        ),
        const SizedBox(height: KineticTokens.spaceMD),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: KineticTokens.spaceSM,
          runSpacing: KineticTokens.spaceXXS,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (safeCurrentKm > 0)
                  KineticCountUp(
                    value: metrics.displayTotalDistance,
                    decimalPlaces: 1,
                    style: heroStyle,
                  )
                else
                  Text(
                    '—',
                    semanticsLabel: metrics.isVi
                        ? 'Chưa xác minh quãng đường'
                        : 'Distance unavailable',
                    style: heroStyle.copyWith(color: colors.textSecondary),
                  ),
                if (safeCurrentKm > 0)
                  Text(
                    metrics.distanceUnit,
                    style: KineticTypography.headlineSmall.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
              ],
            ),
            if (metrics.percentChange != null || metrics.isNewBenchmark)
              _buildComparisonPill(colors, platform, highContrast),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          metrics.body,
          style: KineticTypography.tabular(
            KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
            platform: platform,
          ),
        ),
      ],
    );
  }
}
