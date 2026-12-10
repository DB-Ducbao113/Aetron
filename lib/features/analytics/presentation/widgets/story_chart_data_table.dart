import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/story_bento_calculator.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class StorySelectedDayBanner extends StatelessWidget {
  const StorySelectedDayBanner({
    super.key,
    required this.dayName,
    required this.exactDistance,
    required this.distanceUnit,
    required this.isVi,
    required this.onDismiss,
  });

  final String dayName;
  final String exactDistance;
  final String distanceUnit;
  final bool isVi;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = analyticsHighContrastOf(context, colors);
    final displayText = '$dayName · $exactDistance $distanceUnit';
    final spoken = isVi
        ? 'Đã chọn $dayName, $exactDistance $distanceUnit'
        : 'Selected $dayName, $exactDistance $distanceUnit';
    final dismissLabel = isVi ? 'Ẩn chi tiết ngày' : 'Hide day details';

    return Container(
      key: const Key('stats05-selected-day-detail'),
      width: double.infinity,
      padding: const EdgeInsets.only(left: KineticTokens.spaceSM),
      decoration: BoxDecoration(
        color: colors.primaryTint,
        border: Border.all(
          color: highContrast
              ? colors.primary
              : colors.primary.withValues(alpha: 0.28),
          width: highContrast ? 1.5 : 0.75,
        ),
        borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              liveRegion: true,
              label: spoken,
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  displayText,
                  softWrap: true,
                  style: KineticTypography.tabular(
                    KineticTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                    platform: platform,
                  ),
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: dismissLabel,
            excludeSemantics: true,
            onTap: onDismiss,
            child: KineticPressable(
              onTap: onDismiss,
              haptic: true,
              minWidth: KineticTokens.minTouchTarget,
              minHeight: KineticTokens.minTouchTarget,
              borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
              child: Center(
                child: BladeIcon(
                  BladeIconName.x,
                  size: 15,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StoryChartDataTable extends StatelessWidget {
  const StoryChartDataTable({
    super.key,
    required this.metrics,
    this.selectedDayIndex,
    this.onSelectDay,
  });

  final StoryBentoMetrics metrics;
  final int? selectedDayIndex;
  final ValueChanged<int>? onSelectDay;

  Widget _buildHeader(KineticColors colors) {
    final style = KineticTypography.unitLabel.copyWith(
      color: colors.textSecondary,
      letterSpacing: 0.3,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(metrics.isVi ? 'Thứ' : 'Day', style: style),
          ),
          Expanded(
            flex: 4,
            child: Text(
              metrics.isVi ? 'Quãng đường' : 'Distance',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              metrics.isVi ? 'Tỷ trọng' : 'Share',
              textAlign: TextAlign.end,
              style: style,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(KineticColors colors, TargetPlatform platform, int index) {
    final rowStyle = KineticTypography.tabular(
      KineticTypography.caption.copyWith(color: colors.textPrimary),
      platform: platform,
    );
    final km = metrics.dayDistancesKm[index];
    final distanceText = km > 0
        ? '${metrics.toDisplayDistance(km).toStringAsFixed(2)} ${metrics.distanceUnit}'
        : '0 ${metrics.distanceUnit}';
    final share = metrics.sharePercentFor(km);
    final isSelected = selectedDayIndex == index;
    final dayLabel = metrics.dayNames[index];
    final spoken = '$dayLabel, $distanceText, $share%';
    final handler = onSelectDay == null ? null : () => onSelectDay!(index);

    final rowContent = KineticPressable(
      onTap: handler,
      haptic: handler != null,
      minHeight: KineticTokens.minTouchTarget,
      child: Container(
        color: isSelected ? colors.primaryTint : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(
                dayLabel,
                style: rowStyle.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(
                distanceText,
                textAlign: TextAlign.end,
                style: rowStyle,
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                '$share%',
                textAlign: TextAlign.end,
                style: rowStyle.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: handler != null,
      selected: handler != null ? isSelected : null,
      label: spoken,
      excludeSemantics: true,
      onTap: handler,
      child: rowContent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return wrapAnalyticsDataTable(
      context: context,
      colors: colors,
      child: Column(
        children: [
          _buildHeader(colors),
          for (var i = 0; i < 7; i++) ...[
            const KineticHairline(),
            _buildRow(colors, platform, i),
          ],
        ],
      ),
    );
  }
}
