import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_period_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_view_cache.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/key_telemetry_metric_cell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticKeyTelemetryBento extends StatelessWidget {
  const KineticKeyTelemetryBento({
    super.key,
    required this.workouts,
    required this.useMetricUnits,
    required this.isVi,
    this.coverageById,
  });

  final List<WorkoutSession> workouts;
  final bool useMetricUnits;
  final bool isVi;
  final Map<String, CachedWorkoutCoverage>? coverageById;

  (double, int, int?, int) _aggregate() {
    final distance = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.distance,
    ).fold<double>(0, (sum, workout) => sum + workout.distanceKm);
    final duration = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.duration,
    ).fold<int>(0, (sum, workout) => sum + workout.durationSec);
    final energy = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.calories,
    );
    int? calories = energy.isEmpty ? null : 0;
    for (final workout in energy) {
      final cached = matchingCachedCoverage(workout, coverageById);
      final value = cached != null
          ? cached.displayCaloriesKcal
          : workout.displayCaloriesKcal;
      calories = value != null && calories != null
          ? calories + value.round()
          : null;
    }
    return (
      distance,
      duration,
      calories,
      WorkoutEligibility.credited(workouts).length,
    );
  }

  List<KeyTelemetryMetricCell> _buildCells(KineticColors colors) {
    final (totalDistKm, totalDurationSec, totalCalories, workoutCount) =
        _aggregate();
    final displayDistance = useMetricUnits
        ? totalDistKm
        : WorkoutFormatters.kmToMi(totalDistKm);
    final distanceUnit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    );
    final durationStr = totalDurationSec > 0
        ? WorkoutFormatters.formatDurationFromSeconds(totalDurationSec)
        : '00:00';
    final hasCalories = totalCalories != null && totalCalories > 0;
    final caloriesStr = hasCalories
        ? formatWholeNumberWithCommas(totalCalories)
        : '—';
    final lang = isVi ? AppLanguage.vi : AppLanguage.en;
    final timeAccent = colors.isDark ? colors.secondary : colors.goalSkyText;
    final unavailable = isVi ? 'Chưa có dữ liệu' : 'Unavailable';

    return [
      KeyTelemetryMetricCell(
        label: isVi ? 'Quãng đường' : 'Distance',
        value: displayDistance > 0 ? displayDistance.toStringAsFixed(1) : '—',
        numericValue: displayDistance > 0 ? displayDistance : null,
        decimalPlaces: 1,
        unit: displayDistance > 0 ? distanceUnit : '',
        unavailableLabel: unavailable,
        icon: BladeIconName.route,
        accentColor: colors.primary,
      ),
      KeyTelemetryMetricCell(
        label: AppTranslations.get('elapsed_time', lang),
        value: durationStr,
        unit: '',
        unavailableLabel: unavailable,
        icon: BladeIconName.clock,
        accentColor: timeAccent,
      ),
      KeyTelemetryMetricCell(
        label: isVi ? 'Năng lượng' : 'Calories',
        value: caloriesStr,
        numericValue: hasCalories ? totalCalories : null,
        formatter: formatWholeNumberWithCommas,
        unit: hasCalories ? 'kcal' : '',
        unavailableLabel: unavailable,
        icon: BladeIconName.flame,
        accentColor: colors.mixWalkText,
      ),
      KeyTelemetryMetricCell(
        label: isVi ? 'Buổi tập' : 'Sessions',
        value: formatWholeNumberWithCommas(workoutCount),
        numericValue: workoutCount,
        formatter: formatWholeNumberWithCommas,
        unit: isVi ? 'buổi' : 'workouts',
        unavailableLabel: unavailable,
        icon: BladeIconName.target,
        accentColor: colors.primary,
      ),
    ];
  }

  Widget _buildSingleColumn(List<KeyTelemetryMetricCell> cells) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cells.length; i++) ...[
          if (i > 0) const KineticHairline(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: KineticTokens.spaceMD,
              vertical: KineticTokens.spaceSM,
            ),
            child: cells[i],
          ),
        ],
      ],
    );
  }

  Widget _buildPairRow(
    KeyTelemetryMetricCell left,
    KeyTelemetryMetricCell right, {
    required EdgeInsets leftPadding,
    required EdgeInsets rightPadding,
    required double topIndent,
    required double bottomIndent,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(padding: leftPadding, child: left),
          ),
          KineticHairline(
            axis: Axis.vertical,
            indent: topIndent,
            endIndent: bottomIndent,
          ),
          Expanded(
            child: Padding(padding: rightPadding, child: right),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoByTwo(List<KeyTelemetryMetricCell> cells) {
    return Column(
      children: [
        _buildPairRow(
          cells[0],
          cells[1],
          leftPadding: const EdgeInsets.fromLTRB(16, 12, 12, 14),
          rightPadding: const EdgeInsets.fromLTRB(12, 12, 16, 14),
          topIndent: 8,
          bottomIndent: 0,
        ),
        const KineticHairline(indent: 16, endIndent: 16),
        _buildPairRow(
          cells[2],
          cells[3],
          leftPadding: const EdgeInsets.fromLTRB(16, 14, 12, 16),
          rightPadding: const EdgeInsets.fromLTRB(12, 14, 16, 16),
          topIndent: 0,
          bottomIndent: 8,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final cells = _buildCells(colors);
    final baseFont = KineticTypography.bodySmall.fontSize ?? 12.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(baseFont) / baseFont;

    return KineticCard(
      useLiquidGlass: false,
      padding: EdgeInsets.zero,
      borderRadius: KineticTokens.radiusCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Semantics(
              header: true,
              child: Text(
                isVi ? 'Chỉ số chính' : 'Key metrics',
                style: KineticTypography.cardEyebrowOf(
                  colors,
                  color: colors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.15),
              ),
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth <= 300 && textScale >= 1.8
                ? _buildSingleColumn(cells)
                : _buildTwoByTwo(cells),
          ),
        ],
      ),
    );
  }
}
