import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticKeyTelemetryBento extends StatelessWidget {
  final List<WorkoutSession> workouts;
  final bool useMetricUnits;
  final bool isVi;

  const KineticKeyTelemetryBento({
    super.key,
    required this.workouts,
    required this.useMetricUnits,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final credited = WorkoutEligibility.credited(workouts);
    final totalDistKm = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.distance,
    ).fold<double>(0, (sum, w) => sum + w.distanceKm);
    final totalDurationSec = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.duration,
    ).fold<int>(0, (sum, w) => sum + w.durationSec);
    final energy = WorkoutEligibility.credited(
      workouts,
      metric: FitnessCreditMetric.calories,
    );
    int? totalCalories = energy.isEmpty ? null : 0;
    for (final w in energy) {
      final calories = w.displayCaloriesKcal;
      totalCalories = calories != null && totalCalories != null
          ? totalCalories + calories.round()
          : null;
    }

    final displayDistance = useMetricUnits
        ? totalDistKm
        : WorkoutFormatters.kmToMi(totalDistKm);
    final distanceUnit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    );
    final durationStr = totalDurationSec > 0
        ? WorkoutFormatters.formatDurationFromSeconds(totalDurationSec)
        : '00:00';

    final caloriesStr = totalCalories != null && totalCalories > 0
        ? totalCalories.toString().replaceAllMapped(
            RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
            (m) => '${m[1]},',
          )
        : '—';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isVi ? 'Chỉ số tổng hợp' : 'Key telemetry',
          style: KineticTypography.cardEyebrowOf(colors),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        Row(
          children: [
            Expanded(
              child: _TelemetryCard(
                label: isVi ? 'Quãng đường' : 'Distance',
                value: displayDistance > 0
                    ? displayDistance.toStringAsFixed(1)
                    : '—',
                numericValue: displayDistance > 0 ? displayDistance : null,
                decimalPlaces: 1,
                unit: displayDistance > 0 ? distanceUnit.toUpperCase() : '',
                icon: Icons.route_rounded,
                accentColor: colors.primary,
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Expanded(
              child: _TelemetryCard(
                label: AppTranslations.get(
                  'elapsed_time',
                  isVi ? AppLanguage.vi : AppLanguage.en,
                ),
                value: durationStr,
                unit: '',
                icon: Icons.timer_rounded,
                accentColor: colors.secondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        Row(
          children: [
            Expanded(
              child: _TelemetryCard(
                label: isVi ? 'Năng lượng' : 'Calories',
                value: caloriesStr,
                numericValue: totalCalories != null && totalCalories > 0
                    ? totalCalories
                    : null,
                decimalPlaces: 0,
                unit: totalCalories != null && totalCalories > 0 ? 'kcal' : '',
                icon: Icons.local_fire_department_rounded,
                accentColor: colors.tertiary,
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Expanded(
              child: _TelemetryCard(
                label: isVi ? 'Buổi tập' : 'Sessions',
                value: '${credited.length}',
                numericValue: credited.length,
                decimalPlaces: 0,
                unit: isVi ? 'buổi' : 'workouts',
                icon: Icons.sports_score_rounded,
                accentColor: colors.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TelemetryCard extends StatelessWidget {
  final String label;
  final String value;
  final num? numericValue;
  final int decimalPlaces;
  final String unit;
  final IconData icon;
  final Color accentColor;

  const _TelemetryCard({
    required this.label,
    required this.value,
    this.numericValue,
    this.decimalPlaces = 0,
    required this.unit,
    required this.icon,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    return KineticCard(
      useLiquidGlass: true,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      borderRadius: 21,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceXXS),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: 0.12),
                ),
                child: Icon(icon, size: 15, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (numericValue != null)
                  KineticCountUp(
                    value: numericValue!,
                    decimalPlaces: decimalPlaces,
                    style: KineticTypography.metricCompact.copyWith(
                      color: colors.textPrimary,
                    ),
                  )
                else
                  Text(
                    value,
                    style: KineticTypography.metricCompact.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: KineticTokens.spaceXXS),
                  Text(
                    unit,
                    style: KineticTypography.unitLabel.copyWith(
                      color: accentColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
