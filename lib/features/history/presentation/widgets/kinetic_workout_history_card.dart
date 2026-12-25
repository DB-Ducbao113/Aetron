import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_eligibility.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class KineticWorkoutHistoryCard extends StatelessWidget {
  final WorkoutSession workout;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  const KineticWorkoutHistoryCard({
    super.key,
    required this.workout,
    required this.useMetricUnits,
    required this.currentLang,
  });

  IconData _getActivityIcon(String type) {
    switch (type.toLowerCase()) {
      case 'cycling':
        return Icons.directions_bike_rounded;
      case 'walking':
        return Icons.directions_walk_rounded;
      case 'running':
      default:
        return Icons.directions_run_rounded;
    }
  }

  String _getActivityName(String type, AppLanguage lang) {
    switch (type.toLowerCase()) {
      case 'cycling':
        return lang == AppLanguage.vi ? 'Đạp xe' : 'Cycling';
      case 'walking':
        return lang == AppLanguage.vi ? 'Đi bộ' : 'Walking';
      case 'running':
      default:
        return lang == AppLanguage.vi ? 'Chạy bộ' : 'Running';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final calorieDisplay = SavedCalorieProjection.resolve(
      workout,
      proof: LocalCalorieProofStore.resolveForWorkout(workout),
    );
    final isCycling = workout.activityType.toLowerCase() == 'cycling';
    final activityIcon = _getActivityIcon(workout.activityType);
    final activityName = _getActivityName(workout.activityType, currentLang);
    final timeStr = DateFormat('HH:mm').format(workout.startedAt.toLocal());
    final verificationLabel = switch (WorkoutEligibility.status(workout)) {
      WorkoutEligibilityStatus.pending => 'Verification pending',
      WorkoutEligibilityStatus.unverified => 'Unverified · Not credited',
      WorkoutEligibilityStatus.invalid => 'Ineligible · Not credited',
      _ => null,
    };

    final distanceKm = workout.distanceKm;
    final measurement = workout.measurementCoverage;
    final distanceStr =
        WorkoutFormatters.canDisplayDistance(
          distanceKm: distanceKm,
          distanceAvailability:
              measurement.coverage?.metricAvailability.distance,
          isCoverageMalformed: measurement.isMalformed,
        )
        ? WorkoutFormatters.formatDistance(
            distanceKm,
            useMetric: useMetricUnits,
            decimals: 2,
          )
        : '--';

    final durationStr = workout.durationSec > 0
        ? WorkoutFormatters.formatDurationFromSeconds(workout.durationSec)
        : '0s';

    final primarySpeedKmh = WorkoutFormatters.computePrimaryAvgSpeedKmh(
      distanceKm: distanceKm,
      elapsedActiveSec: workout.durationSec,
      coverage: measurement.coverage,
      isCoverageMalformed: measurement.isMalformed,
    );

    final paceSpeedStr = isCycling
        ? (primarySpeedKmh != null
              ? '${(useMetricUnits ? primarySpeedKmh : WorkoutFormatters.kmhToMph(primarySpeedKmh)).toStringAsFixed(1)} ${WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits)}'
              : '--')
        : WorkoutFormatters.formatPaceFromDistanceAndDuration(
            distanceKm: distanceKm,
            durationSec: workout.durationSec,
            coverage: measurement.coverage,
            isCoverageMalformed: measurement.isMalformed,
            useMetric: useMetricUnits,
          );

    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(17),
      borderRadius: 21,
      onTap: () {
        HapticFeedback.lightImpact();
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => WorkoutDetailsScreen(
              workoutId: workout.id,
              initialWorkout: workout,
            ),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Activity Pill + Time + Arrow
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: KineticTokens.spaceXS,
                  runSpacing: KineticTokens.spaceXS,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.11),
                        borderRadius: BorderRadius.circular(
                          KineticTokens.radiusPill,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(activityIcon, size: 12, color: colors.primary),
                          const SizedBox(width: 4),
                          Text(
                            activityName,
                            style: KineticTypography.unitLabel.copyWith(
                              color: colors.primary,
                              fontSize: 10,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      timeStr,
                      style: KineticTypography.bodySmall.copyWith(
                        color: colors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              BladeIcon(BladeIconName.chevR, size: 16, color: colors.textMuted),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceSM),

          // Main Metrics Row
          Wrap(
            spacing: KineticTokens.spaceSM,
            runSpacing: KineticTokens.spaceXS,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    distanceStr.replaceAll(RegExp(r'[a-zA-Z]'), '').trim(),
                    style: KineticTypography.metricMedium.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  Text(
                    useMetricUnits ? 'KM' : 'MI',
                    style: KineticTypography.label.copyWith(
                      color: colors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(Icons.timer_rounded, size: 12, color: colors.textMuted),
                  Text(
                    durationStr,
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(Icons.speed_rounded, size: 12, color: colors.textMuted),
                  Text(
                    paceSpeedStr,
                    style: KineticTypography.bodySmall.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Semantics(
                container: true,
                excludeSemantics: true,
                label: calorieDisplay.semantics(
                  isVi: currentLang == AppLanguage.vi,
                ),
                child: Text(
                  calorieDisplay.format(),
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (verificationLabel != null) ...[
            const SizedBox(height: KineticTokens.spaceXS),
            Text(
              verificationLabel,
              style: KineticTypography.unitLabel.copyWith(
                color: colors.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
