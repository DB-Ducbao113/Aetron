import 'dart:math' as math;

import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class StreakCoreMetricsRow extends StatelessWidget {
  final int days;
  final int longestDays;
  final int targetDays;
  final StreakTierSpec tier;
  final bool isVi;

  const StreakCoreMetricsRow({
    super.key,
    required this.days,
    required this.longestDays,
    required this.targetDays,
    required this.tier,
    required this.isVi,
  });

  String _formatDays(int count) {
    if (isVi) return '$count ngày';
    return count == 1 ? '1 day' : '$count days';
  }

  String _formatRemaining(int remaining) {
    if (isVi) return 'Còn $remaining ngày';
    return remaining == 1 ? '1 day left' : '$remaining days left';
  }

  Widget _buildMetricCard({
    required BuildContext context,
    required KineticColors colors,
    required Color accent,
    required BladeIconName icon,
    required String title,
    required String value,
    required String caption,
    double? progress,
    String? progressSemantic,
  }) {
    final platform = Theme.of(context).platform;
    final valueStyle = KineticTypography.tabular(
      KineticTypography.headlineMedium.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w800,
      ),
      platform: platform,
    );

    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final iconFill = colors.glassInnerTint(
      context,
      accent,
      opaqueFallback: accent.withValues(alpha: colors.isDark ? 0.18 : 0.11),
    );

    return Container(
      padding: const EdgeInsets.all(KineticTokens.spaceSM),
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusLG,
          side: BorderSide(
            color: highContrast
                ? colors.borderControl
                : colors.glassInnerBorder(context),
            width: highContrast ? 1.5 : 0.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(KineticTokens.spaceXXS + 1),
                decoration: BoxDecoration(
                  color: iconFill,
                  shape: BoxShape.circle,
                ),
                child: BladeIcon(icon, color: accent, size: 14),
              ),
              const SizedBox(width: KineticTokens.spaceXS),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: valueStyle, maxLines: 1),
          ),
          const SizedBox(height: KineticTokens.spaceXXS),
          Text(
            caption,
            style: KineticTypography.tabular(
              KineticTypography.bodySmall.copyWith(
                color: accent,
                fontWeight: FontWeight.w600,
              ),
              platform: platform,
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: KineticTokens.spaceXS),
            Semantics(
              container: true,
              label: title,
              value: progressSemantic,
              child: ExcludeSemantics(
                child: KineticProgressTrack(
                  progress: progress,
                  height: 5.0,
                  fillColor: accent,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final remaining = math.max(0, targetDays - days);
    final targetProgress = targetDays > 0
        ? (days / targetDays).clamp(0.0, 1.0)
        : 0.0;
    final dormantAccent = colors.isDark ? colors.primary : colors.splitFastest;
    final targetAccent = tier.isDormant ? dormantAccent : tier.textColor;

    final bestCard = _buildMetricCard(
      context: context,
      colors: colors,
      accent: colors.tertiaryText,
      icon: BladeIconName.trophy,
      title: isVi ? 'Kỷ lục tốt nhất' : 'Best streak',
      value: _formatDays(longestDays),
      caption: isVi ? 'Kỷ lục cá nhân' : 'Personal record',
    );
    final nextCard = _buildMetricCard(
      context: context,
      colors: colors,
      accent: targetAccent,
      icon: BladeIconName.flag,
      title: isVi ? 'Mốc tiếp theo' : 'Next target',
      value: _formatDays(targetDays),
      caption: _formatRemaining(remaining),
      progress: targetProgress,
      progressSemantic: '$days / $targetDays',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 250 || textScale >= 1.85) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              bestCard,
              const SizedBox(height: KineticTokens.spaceSM),
              nextCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: bestCard),
              const SizedBox(width: KineticTokens.spaceSM),
              Expanded(child: nextCard),
            ],
          ),
        );
      },
    );
  }
}
