import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/workout_telemetry_helpers.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticSplitRow extends StatelessWidget {
  const KineticSplitRow({
    super.key,
    required this.split,
    required this.isFastest,
    required this.barRatio,
    required this.useMetricUnits,
    required this.showSpeed,
    required this.showDurationColumn,
    required this.currentLang,
  });

  final WorkoutLapSplit split;
  final bool isFastest;
  final double barRatio;
  final bool useMetricUnits;
  final bool showSpeed;
  final bool showDurationColumn;
  final AppLanguage currentLang;

  String _formatRate() {
    if (showSpeed) {
      return normalizeWorkoutMissingMetric(
        WorkoutFormatters.formatSplitSpeed(split, useMetric: useMetricUnits),
      );
    }
    return formatSafeSplitPace(split.paceMinPerKm, useMetric: useMetricUnits);
  }

  String _formatMetricLabel() {
    final dist = split.distanceKm;
    if (!dist.isFinite || dist < 0) return kWorkoutMissingMetric;
    if ((dist - 1.0).abs() < 0.01) return 'Km ${split.index}';
    return '${normalizeWorkoutMissingMetric(dist.toStringAsFixed(2))} km';
  }

  String _formatImperialDistance() {
    final dist = split.distanceKm;
    if (!dist.isFinite || dist < 0) return kWorkoutMissingMetric;
    final miles = WorkoutFormatters.kmToMi(dist);
    if (!miles.isFinite) return kWorkoutMissingMetric;
    return '${normalizeWorkoutMissingMetric(miles.toStringAsFixed(2))} mi';
  }

  Widget _buildLapLabel(
    KineticColors colors,
    TargetPlatform platform,
    bool isVi,
  ) {
    final labelColor = isFastest ? colors.primary : colors.textSecondary;
    final weight = isFastest ? FontWeight.w700 : FontWeight.w600;
    if (useMetricUnits) {
      return SizedBox(
        width: 58,
        child: buildTabularMixedText(
          _formatMetricLabel(),
          baseStyle: KineticTypography.bodySmall.copyWith(
            color: labelColor,
            fontWeight: weight,
          ),
          platform: platform,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }
    final prefix = isVi ? 'Chặng' : 'Split';
    return SizedBox(
      width: 68,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          buildTabularMixedText(
            '$prefix ${split.index}',
            baseStyle: KineticTypography.caption.copyWith(
              color: labelColor,
              fontWeight: weight,
            ),
            platform: platform,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
          buildTabularMixedText(
            _formatImperialDistance(),
            baseStyle: KineticTypography.caption.copyWith(
              color: colors.textSecondary,
            ),
            platform: platform,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildPaceBar(KineticColors colors, bool highContrast) {
    final trackColor = colors.isDark
        ? const Color(0xFF16283E)
        : const Color(0xFFEAF3FF);
    final fastestBase = colors.isDark
        ? const Color(0xFF58B0FF)
        : const Color(0xFF005EC4);
    final fastestFill = highContrast ? colors.primary : fastestBase;
    final regularFill = colors.primary.withValues(
      alpha: colors.isDark ? 0.66 : 0.78,
    );
    final safeRatio = barRatio.isFinite
        ? barRatio.clamp(0.2, 1.0).toDouble()
        : 0.2;
    final radius = BorderRadius.circular(4);
    final fillBox = DecoratedBox(
      decoration: BoxDecoration(
        color: isFastest ? fastestFill : regularFill,
        borderRadius: radius,
      ),
      child: isFastest
          ? const SizedBox.expand()
          : const CustomPaint(painter: StandardSplitBarTickPainter()),
    );
    return ExcludeSemantics(
      child: Container(
        height: 8,
        decoration: BoxDecoration(
          color: trackColor,
          borderRadius: radius,
          border: highContrast
              ? Border.all(color: colors.borderControl, width: 1.2)
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: safeRatio,
              heightFactor: 1.0,
              child: fillBox,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFastestBadge(
    KineticColors colors,
    bool highContrast,
    bool isVi,
  ) {
    final badgeColor = colors.isDark
        ? const Color(0xFF64B5FF)
        : const Color(0xFF0B57D0);
    return Container(
      margin: const EdgeInsets.only(top: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: colors.isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: highContrast
            ? Border.all(color: colors.borderControl, width: 1.2)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(BladeIconName.star, size: 10, color: badgeColor),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              isVi ? 'Nhanh nhất' : 'Fastest',
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                color: colors.textPrimary,
                fontSize: 11.0,
                fontWeight: FontWeight.w700,
                height: 1.1,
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
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final safeSec = split.durationSeconds > 0 ? split.durationSeconds : 0;
    final durationText = WorkoutFormatters.formatDurationFromSeconds(safeSec);
    final rateText = _formatRate();
    final isMissingRate = rateText == kWorkoutMissingMetric;
    final rateColor = isFastest ? colors.primary : colors.textPrimary;
    final durStyle = KineticTypography.tabular(
      KineticTypography.caption.copyWith(color: colors.textSecondary),
      platform: platform,
    );

    return Row(
      children: [
        _buildLapLabel(colors, platform, isVi),
        const SizedBox(width: 8),
        Expanded(child: _buildPaceBar(colors, highContrast)),
        if (showDurationColumn) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 56,
            child: Text(
              durationText,
              textAlign: TextAlign.right,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: durStyle.copyWith(fontSize: 12),
            ),
          ),
        ],
        const SizedBox(width: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 74, maxWidth: 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                label: isMissingRate
                    ? missingMetricSemanticsLabel(currentLang)
                    : rateText,
                excludeSemantics: isMissingRate,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    rateText,
                    maxLines: 1,
                    softWrap: false,
                    style: KineticTypography.tabular(
                      KineticTypography.bodySmall.copyWith(
                        color: rateColor,
                        fontWeight: FontWeight.w700,
                      ),
                      platform: platform,
                    ),
                  ),
                ),
              ),
              if (!showDurationColumn)
                Text(
                  durationText,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: durStyle,
                ),
              if (isFastest) _buildFastestBadge(colors, highContrast, isVi),
            ],
          ),
        ),
      ],
    );
  }
}
