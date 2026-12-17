import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_metric_tile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

export 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_mini_metrics_card.dart';

class KineticLiveMetricsHud extends StatelessWidget {
  const KineticLiveMetricsHud({
    super.key,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.speedKmh,
    required this.avgSpeedKmh,
    required this.calories,
    this.caloriesLessThanOne = false,
    required this.stepCount,
    this.cadenceSpm = 0,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    this.isLargeMetricsMode = false,
    this.distanceSource = 'gps',
  });

  final double distanceMeters;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double speedKmh;
  final double avgSpeedKmh;
  final int? calories;
  final bool caloriesLessThanOne;
  final int stepCount;
  final int cadenceSpm;
  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final bool isLargeMetricsMode;
  final String distanceSource;

  Widget _buildHeroDistance(
    KineticColors colors,
    TargetPlatform platform,
    FormattedLiveDistance distance,
  ) => Center(
    child: Semantics(
      container: true,
      label: isVi ? 'Quãng đường' : 'Distance',
      value: distance.semanticValue,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  distance.valueText,
                  style: KineticTypography.tabular(
                    KineticTypography.metricMega.copyWith(
                      fontSize: isLargeMetricsMode ? 64 : 56,
                      color: colors.textPrimary,
                    ),
                    platform: platform,
                  ),
                ),
                if (distance.unitText.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    distance.unitText,
                    style: KineticTypography.metricUnit.copyWith(
                      color: colors.primary,
                      letterSpacing: 0.15,
                      fontSize: isLargeMetricsMode ? 20 : 17,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (distance.statusNote != null) ...[
            const SizedBox(height: 4),
            Text(
              distance.statusNote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _buildPair(Widget first, Widget second, {required bool stacked}) {
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 6),
            child: KineticHairline(thickness: 0.5),
          ),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 4),
        Expanded(child: second),
      ],
    );
  }

  Widget _buildRightTertiaryTile(bool isCycling, {required bool showDivider}) {
    if (isCycling) {
      final safeAvg = safeNonNegativeFinite(avgSpeedKmh);
      final converted = useMetricUnits
          ? safeAvg
          : safeNonNegativeFinite(WorkoutFormatters.kmhToMph(safeAvg));
      return KineticLiveMetricTile(
        label: isVi ? 'Tốc độ TB' : 'Avg Speed',
        icon: BladeIconName.chart,
        value: converted.toStringAsFixed(1),
        unit: WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits),
        showLeftDivider: showDivider,
        isLarge: isLargeMetricsMode,
      );
    }
    final safeSteps = safeNonNegativeInt(stepCount);
    final safeCadence = safeNonNegativeInt(cadenceSpm);
    final fallbackNote = isVi ? 'Tổng số bước' : 'Total steps';
    return KineticLiveMetricTile(
      label: isVi ? 'Bước chân' : 'Steps',
      icon: BladeIconName.walk,
      value: '$safeSteps',
      unit: isVi ? 'bước' : 'steps',
      note: safeCadence > 0 ? '$safeCadence spm' : fallbackNote,
      showLeftDivider: showDivider,
      isLarge: isLargeMetricsMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isCycling = ActivityVisualSpec.isCyclingType(activityType);
    final distance = formatLiveDistance(
      distanceMeters: distanceMeters,
      useMetricUnits: useMetricUnits,
      distanceSource: distanceSource,
      isVi: isVi,
    );
    final paceSpeed = buildLivePaceSpeedDisplay(
      isCycling: isCycling,
      speedKmh: speedKmh,
      avgSpeedKmh: avgSpeedKmh,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
    );
    final elapsed = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(durationSeconds),
    );
    final moving = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(movingTimeSeconds),
    );
    final movingLabel = isVi ? 'Di chuyển' : 'Moving';
    final safeCalories = calories == null
        ? null
        : safeNonNegativeInt(calories!);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final cardBorder = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final cardShadows = highContrast || colors.isDark
        ? null
        : KineticTokens.shadowCardLight();

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 300 ||
            (constraints.maxWidth < 340 && textScale >= 1.6);
        final showDivider = !stacked;
        final minHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : constraints.minHeight;
        final secondaryCard = DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.surface1,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(KineticTokens.radiusCard),
              side: BorderSide(
                color: cardBorder,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
            shadows: cardShadows,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPair(
                  KineticLiveMetricTile(
                    label: paceSpeed.label,
                    icon: isCycling ? BladeIconName.bolt : BladeIconName.run,
                    value: paceSpeed.value,
                    unit: paceSpeed.unit,
                    note: paceSpeed.note,
                    isNotePositive: paceSpeed.isPositive,
                    isLarge: isLargeMetricsMode,
                  ),
                  KineticLiveMetricTile(
                    label: isVi ? 'Thời gian' : 'Time',
                    icon: BladeIconName.clock,
                    value: elapsed,
                    unit: '',
                    note: '$movingLabel: $moving',
                    showLeftDivider: showDivider,
                    isLarge: isLargeMetricsMode,
                  ),
                  stacked: stacked,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: KineticHairline(thickness: 0.5),
                ),
                _buildPair(
                  KineticLiveMetricTile(
                    label: isVi ? 'Calo' : 'Calories',
                    icon: BladeIconName.flame,
                    value: formatLiveCalories(
                      safeCalories,
                      lessThanOne: caloriesLessThanOne,
                    ),
                    unit: safeCalories == null ? '' : 'kcal',
                    isLarge: isLargeMetricsMode,
                  ),
                  _buildRightTertiaryTile(isCycling, showDivider: showDivider),
                  stacked: stacked,
                ),
              ],
            ),
          ),
        );
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeroDistance(colors, platform, distance),
              SizedBox(height: isLargeMetricsMode ? 24 : 16),
              secondaryCard,
            ],
          ),
        );
      },
    );
  }
}
