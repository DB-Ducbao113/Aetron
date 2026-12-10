import 'package:fitness_exercise_application/features/home/presentation/widgets/streak_tier_palette.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class StreakHeroHeader extends StatelessWidget {
  final int days;
  final int longestDays;
  final StreakTierSpec tier;
  final bool isTodayCompleted;
  final bool isVi;

  const StreakHeroHeader({
    super.key,
    required this.days,
    required this.longestDays,
    required this.tier,
    required this.isTodayCompleted,
    required this.isVi,
  });

  String _streakUnitLabel() {
    if (isVi) return 'ngày liên tiếp';
    return days == 1 ? 'day streak' : 'days streak';
  }

  (Color, BladeIconName, String) _resolveStatus(KineticColors colors) {
    if (days == 0) {
      return (
        colors.textSecondary,
        BladeIconName.flame,
        isVi ? 'Chưa bắt đầu chuỗi' : 'No active streak',
      );
    }
    if (isTodayCompleted) {
      return (
        colors.isDark ? colors.successText : const Color(0xFF14532D),
        BladeIconName.check,
        isVi ? 'Hôm nay: Đã hoàn thành' : 'Today secured',
      );
    }
    return (
      colors.isDark ? colors.tertiaryText : colors.streakSpark,
      BladeIconName.bolt,
      isVi ? 'Hôm nay: Cần 1 buổi tập' : '1 workout needed today',
    );
  }

  String _emptyGuidance() {
    if (longestDays > 0) {
      return isVi
          ? 'Hoàn thành 1 buổi tập hôm nay để bắt đầu chuỗi 1 ngày. Thành tích tốt nhất trước đó vẫn được giữ bên dưới.'
          : 'Complete 1 workout today to start a 1-day streak. Your previous best record is kept below.';
    }
    return isVi
        ? 'Hoàn thành 1 buổi tập hôm nay để bắt đầu chuỗi 1 ngày.'
        : 'Complete 1 workout today to start a 1-day streak.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final (statusColor, statusIcon, statusText) = _resolveStatus(colors);
    final activeAlpha = colors.isDark ? 0.20 : 0.12;
    final badgeAlpha = tier.isDormant ? 0.14 : activeAlpha;
    final badgeFill = colors.glassInnerTint(
      context,
      tier.textColor,
      opaqueFallback: tier.textColor.withValues(alpha: badgeAlpha),
    );
    final statusFill = colors.glassInnerTint(
      context,
      statusColor,
      opaqueFallback: statusColor.withValues(
        alpha: colors.isDark ? 0.16 : 0.10,
      ),
    );

    return KineticCard(
      backgroundColor: GlassSurfaceScope.isInsideGlass(context)
          ? colors.glassInnerSurface(context, subtle: true)
          : null,
      borderRadius: KineticTokens.radiusXL,
      padding: const EdgeInsets.symmetric(
        vertical: KineticTokens.spaceLG,
        horizontal: KineticTokens.spaceMD,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: badgeFill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: tier.textColor.withValues(alpha: 0.22),
                    width: 0.75,
                  ),
                ),
                child: Center(
                  child: BladeIcon(
                    BladeIconName.flame,
                    size: 32,
                    color: tier.textColor,
                  ),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceMD),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$days',
                        style: KineticTypography.tabular(
                          KineticTypography.metricMega.copyWith(
                            color: colors.textPrimary,
                          ),
                          platform: platform,
                        ),
                      ),
                    ),
                    const SizedBox(height: KineticTokens.spaceXXS),
                    Text(
                      _streakUnitLabel(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.unitLabel.copyWith(
                        color: tier.textColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: KineticTokens.spaceSM,
              vertical: KineticTokens.spaceXXS + 2,
            ),
            decoration: BoxDecoration(
              color: statusFill,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: Border.all(
                color: statusColor.withValues(alpha: 0.22),
                width: 0.75,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BladeIcon(statusIcon, size: 14, color: statusColor),
                const SizedBox(width: KineticTokens.spaceXXS),
                Flexible(
                  child: Text(
                    statusText,
                    textAlign: TextAlign.center,
                    style: KineticTypography.unitLabel.copyWith(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (days == 0) ...[
            const SizedBox(height: KineticTokens.spaceSM),
            Text(
              _emptyGuidance(),
              textAlign: TextAlign.center,
              style: KineticTypography.bodySmall.copyWith(
                color: colors.textSecondary,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
