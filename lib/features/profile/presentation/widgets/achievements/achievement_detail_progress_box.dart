import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class AchievementDetailProgressBox extends StatelessWidget {
  const AchievementDetailProgressBox({
    super.key,
    required this.badge,
    required this.currentLang,
    this.useMetricUnits = true,
  });

  final AchievementBadge badge;
  final AppLanguage currentLang;
  final bool useMetricUnits;

  String _resolveStatusTitle(bool isVi, bool isUnlocked) {
    if (isUnlocked) {
      return isVi ? 'Trạng thái' : 'Status';
    }
    return isVi ? 'Tiến độ thực hiện' : 'Progress';
  }

  Widget _buildStatusTrailing({
    required KineticColors colors,
    required TargetPlatform platform,
    required bool isVi,
    required bool isUnlocked,
    required TextAlign textAlign,
  }) {
    final style = KineticTypography.bodySmall.copyWith(
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    if (!isUnlocked) {
      final percent = safeBadgeProgressPercent(badge);
      return buildTabularMixedText(
        '$percent%',
        baseStyle: style,
        platform: platform,
        textAlign: textAlign,
      );
    }
    final label = isVi ? 'Đã hoàn thành' : 'Completed';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BladeIcon(BladeIconName.check, size: 13, color: colors.successText),
        const SizedBox(width: 4),
        Flexible(
          child: Text(label, textAlign: textAlign, style: style),
        ),
      ],
    );
  }

  Widget _buildPairRow({
    required Widget leading,
    required Widget trailing,
    required bool stacked,
  }) {
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [leading, const SizedBox(height: 2), trailing],
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: leading),
        const SizedBox(width: KineticTokens.spaceXS),
        Flexible(child: trailing),
      ],
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required KineticColors colors,
    required TargetPlatform platform,
    required bool highContrast,
    required bool stacked,
  }) {
    final isVi = currentLang == AppLanguage.vi;
    final isUnlocked = badge.isUnlocked;
    final trailingAlign = stacked ? TextAlign.start : TextAlign.end;
    final fillColor = isUnlocked ? colors.successText : colors.accentFill;
    final borderColor = highContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    final progressText = formatBadgeProgress(
      badge,
      currentLang,
      useMetricUnits: useMetricUnits,
    );
    final remainingText = formatBadgeRemaining(
      badge,
      currentLang,
      useMetricUnits: useMetricUnits,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusLG,
          side: BorderSide(color: borderColor, width: highContrast ? 1.5 : 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPairRow(
            stacked: stacked,
            leading: Text(
              _resolveStatusTitle(isVi, isUnlocked),
              style: KineticTypography.unitLabel.copyWith(
                color: colors.textSecondary,
                letterSpacing: 0.6,
              ),
            ),
            trailing: _buildStatusTrailing(
              colors: colors,
              platform: platform,
              isVi: isVi,
              isUnlocked: isUnlocked,
              textAlign: trailingAlign,
            ),
          ),
          const SizedBox(height: 10),
          KineticProgressTrack(
            progress: safeBadgeProgress(badge),
            height: 8.0,
            fillColor: fillColor,
          ),
          const SizedBox(height: 8),
          _buildPairRow(
            stacked: stacked,
            leading: buildTabularMixedText(
              progressText,
              baseStyle: KineticTypography.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
              platform: platform,
            ),
            trailing: buildTabularMixedText(
              remainingText,
              textAlign: trailingAlign,
              baseStyle: KineticTypography.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
              platform: platform,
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
    final highContrast = isAchievementHighContrast(context, colors);
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;

    return LayoutBuilder(
      builder: (context, constraints) => _buildBody(
        context: context,
        colors: colors,
        platform: platform,
        highContrast: highContrast,
        stacked: textScale >= 1.45 || constraints.maxWidth < 250,
      ),
    );
  }
}
