import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

class HistoryCalendarDaySummary {
  final int sessionCount;
  final double distanceKm;
  final bool hasDistance;

  const HistoryCalendarDaySummary({
    required this.sessionCount,
    required this.distanceKm,
    required this.hasDistance,
  });
}

class HistoryCalendarDayCell extends StatelessWidget {
  static const Color _selectedForeground = Color(0xFFFFFFFF);
  static final DateFormat _enMonthDayFormat = DateFormat('MMMM d', 'en_US');

  final DateTime date;
  final HistoryCalendarDaySummary? summary;
  final bool isSelected;
  final bool isToday;
  final bool useMetricUnits;
  final bool highContrast;
  final AppLanguage currentLang;
  final VoidCallback onTap;

  const HistoryCalendarDayCell({
    super.key,
    required this.date,
    required this.summary,
    required this.isSelected,
    required this.isToday,
    required this.useMetricUnits,
    required this.highContrast,
    required this.currentLang,
    required this.onTap,
  });

  String _formatCountText(int count, bool isVi) {
    if (isVi) {
      return '$count buổi tập';
    }
    return '$count ${formatHistoryEnglishWorkoutWord(count)}';
  }

  String _buildSemanticsLabel() {
    final isVi = currentLang == AppLanguage.vi;
    final dateText = isVi
        ? '${date.day.toString().padLeft(2, '0')} tháng ${date.month}'
        : _enMonthDayFormat.format(date);
    final todayLabel = isVi ? 'Hôm nay, ' : 'Today, ';
    final todayPrefix = isToday ? todayLabel : '';
    final info = summary;
    if (info == null || info.sessionCount == 0) {
      final emptyText = isVi ? 'không có buổi tập' : 'no workouts';
      return '$todayPrefix$dateText, $emptyText';
    }
    final countText = _formatCountText(info.sessionCount, isVi);
    if (!info.hasDistance) {
      return '$todayPrefix$dateText, $countText';
    }
    final distText = WorkoutFormatters.formatDistance(
      info.distanceKm,
      useMetric: useMetricUnits,
      decimals: 1,
    );
    return '$todayPrefix$dateText, $countText, $distText';
  }

  ShapeDecoration _buildWorkoutsDecoration(KineticColors colors) {
    final fillAlpha = colors.isDark ? 0.14 : 0.08;
    final side = highContrast
        ? BorderSide(color: colors.primary, width: 1.25)
        : BorderSide.none;
    return ShapeDecoration(
      color: colors.primary.withValues(alpha: fillAlpha),
      shape: KineticTokens.squircleBorder(KineticTokens.radiusMD, side: side),
    );
  }

  ShapeDecoration _resolveDecoration(KineticColors colors, bool hasWorkouts) {
    const radius = KineticTokens.radiusMD;
    if (isSelected) {
      final side = highContrast
          ? BorderSide(color: colors.textPrimary, width: 1.5)
          : BorderSide.none;
      return ShapeDecoration(
        color: colors.accentFill,
        shape: KineticTokens.squircleBorder(radius, side: side),
      );
    }
    if (isToday) {
      return ShapeDecoration(
        color: colors.primaryTint,
        shape: KineticTokens.squircleBorder(
          radius,
          side: BorderSide(color: colors.primary, width: 1.25),
        ),
      );
    }
    if (hasWorkouts) {
      return _buildWorkoutsDecoration(colors);
    }
    return ShapeDecoration(shape: KineticTokens.squircleBorder(radius));
  }

  Color _resolveTextColor(KineticColors colors, bool hasWorkouts) {
    if (isSelected) {
      return _selectedForeground;
    }
    if (isToday || hasWorkouts) {
      return colors.textPrimary;
    }
    return colors.textSecondary;
  }

  Widget _buildMarker(Color markerColor, int count, TargetPlatform platform) {
    final dot = DecoratedBox(
      decoration: BoxDecoration(color: markerColor, shape: BoxShape.circle),
      child: const SizedBox.square(dimension: 4.5),
    );
    if (count <= 1) {
      return dot;
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          dot,
          const SizedBox(width: 2),
          Text(
            '$count',
            style: KineticTypography.tabular(
              KineticTypography.caption.copyWith(
                color: markerColor,
                fontWeight: FontWeight.w700,
                height: 1.0,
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
    final count = summary?.sessionCount ?? 0;
    final hasWorkouts = count > 0;
    final textColor = _resolveTextColor(colors, hasWorkouts);
    final markerColor = isSelected ? _selectedForeground : colors.primary;
    final fontWeight = isSelected || isToday || hasWorkouts
        ? FontWeight.w700
        : FontWeight.w500;

    return Semantics(
      button: true,
      selected: isSelected,
      label: _buildSemanticsLabel(),
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: KineticTokens.minTouchTarget,
        ),
        child: KineticPressable(
          onTap: onTap,
          haptic: true,
          pressedOpacity: 0.72,
          behavior: HitTestBehavior.opaque,
          minHeight: KineticTokens.minTouchTarget,
          padding: const EdgeInsets.all(2),
          borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
          child: DecoratedBox(
            decoration: _resolveDecoration(colors, hasWorkouts),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${date.day}',
                      maxLines: 1,
                      style: KineticTypography.tabular(
                        KineticTypography.bodySmall.copyWith(
                          color: textColor,
                          fontWeight: fontWeight,
                        ),
                        platform: platform,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 11,
                    child: Center(
                      child: hasWorkouts
                          ? _buildMarker(markerColor, count, platform)
                          : const SizedBox.shrink(),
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
}
