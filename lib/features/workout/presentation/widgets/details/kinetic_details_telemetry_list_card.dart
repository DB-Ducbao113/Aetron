import 'package:fitness_exercise_application/features/workout/data/local/local_calorie_proof_store.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/saved_calorie_projection.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Single unified telemetry list card for WorkoutDetailsScreen
class KineticDetailsTelemetryListCard extends StatelessWidget {
  final WorkoutSession workout;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  const KineticDetailsTelemetryListCard({
    super.key,
    required this.workout,
    required this.useMetricUnits,
    required this.currentLang,
  });

  bool _hasSteps(String activityType) {
    final t = activityType.toLowerCase();
    return t == 'running' || t == 'walking';
  }

  String _formatSteps(int steps) {
    if (steps >= 1000) {
      return NumberFormat('#,###').format(steps);
    }
    return '$steps';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;

    final displayDistanceKm = workout.distanceKm;
    final distanceUnit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    );
    final totalDurationSec = workout.durationSec;
    final durationFormatted = WorkoutFormatters.formatDurationFromSeconds(
      totalDurationSec,
    );

    final coverageResolution = workout.measurementCoverage;
    final coverage = coverageResolution.coverage;
    final isMalformed = coverageResolution.isMalformed;
    final formattedDistance =
        WorkoutFormatters.canDisplayDistance(
          distanceKm: displayDistanceKm,
          distanceAvailability: coverage?.metricAvailability.distance,
          isCoverageMalformed: isMalformed,
        )
        ? '${(useMetricUnits ? displayDistanceKm : WorkoutFormatters.kmToMi(displayDistanceKm)).toStringAsFixed(2)} $distanceUnit'
        : '--';

    // Honest Moving Time: never substitute totalDurationSec when moving time is 0.
    final String movingTimeFormatted;
    final double? supportedMovingSec;
    if (isMalformed) {
      movingTimeFormatted = '--';
      supportedMovingSec = null;
    } else if (coverage != null) {
      switch (coverage.movingAvailability) {
        case MovingAvailability.confirmedZero:
          movingTimeFormatted = '0:00';
          supportedMovingSec = null;
        case MovingAvailability.unavailable:
        case MovingAvailability.empty:
        case MovingAvailability.legacyUnspecified:
          movingTimeFormatted = '--';
          supportedMovingSec = null;
        case MovingAvailability.complete:
        case MovingAvailability.partial:
          final projectedSec = coverage
              .toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)
              .supportedMovingSec;
          if (coverage.supportedMovingMs > 0) {
            movingTimeFormatted = projectedSec > 0
                ? WorkoutFormatters.formatDurationFromSeconds(projectedSec)
                : '${coverage.supportedMovingExactSec.toStringAsFixed(1)}s';
            supportedMovingSec = coverage.supportedMovingExactSec;
          } else {
            movingTimeFormatted = '--';
            supportedMovingSec = null;
          }
      }
    } else if (workout.movingTimeSec > 0) {
      movingTimeFormatted = WorkoutFormatters.formatDurationFromSeconds(
        workout.movingTimeSec,
      );
      supportedMovingSec = workout.movingTimeSec.toDouble();
    } else {
      movingTimeFormatted = '--';
      supportedMovingSec = null;
    }

    // Honest Stationary Time: ONLY from confirmed_stationary_ms (never
    // durationSec - movingSec when unknown coverage exists or on legacy rows).
    final String stationaryTimeFormatted;
    if (isMalformed || coverage == null) {
      stationaryTimeFormatted = '--';
    } else if (coverage.confirmedStationaryMs > 0) {
      final projectedStationarySec = coverage
          .toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)
          .confirmedStationarySec;
      stationaryTimeFormatted = projectedStationarySec > 0
          ? WorkoutFormatters.formatDurationFromSeconds(projectedStationarySec)
          : '${coverage.confirmedStationaryExactSec.toStringAsFixed(1)}s';
    } else if (coverage.unknownActiveMs == 0 && coverage.elapsedActiveMs > 0) {
      stationaryTimeFormatted = '0s';
    } else {
      stationaryTimeFormatted = '--';
    }

    final isCycling = workout.activityType.toLowerCase() == 'cycling';

    // Primary Avg Speed & Avg Pace: canonical official distanceKm / elapsedActiveSec.
    // Never silently overridden by raw audit effectivePaceSecPerKm.
    final double? primarySpeedKmh =
        (isMalformed ||
            coverage?.metricAvailability.avgSpeed ==
                MetricAvailabilityStatus.unavailable ||
            coverage?.metricAvailability.avgSpeed ==
                MetricAvailabilityStatus.notApplicable)
        ? null
        : WorkoutFormatters.computePrimaryAvgSpeedKmh(
            distanceKm: displayDistanceKm,
            elapsedActiveSec: totalDurationSec,
            coverage: coverage,
          );
    final double? primaryPaceMinPerKm =
        (isMalformed ||
            coverage?.metricAvailability.avgPace ==
                MetricAvailabilityStatus.unavailable ||
            coverage?.metricAvailability.avgPace ==
                MetricAvailabilityStatus.notApplicable)
        ? null
        : WorkoutFormatters.computePrimaryPaceMinPerKm(
            distanceKm: displayDistanceKm,
            elapsedActiveSec: totalDurationSec,
            coverage: coverage,
          );

    final avgPace = primaryPaceMinPerKm != null
        ? WorkoutFormatters.formatSplitPace(
            primaryPaceMinPerKm,
            useMetric: useMetricUnits,
          )
        : '--';

    final speedUnit = WorkoutFormatters.speedUnitLabel(
      useMetric: useMetricUnits,
    );
    final avgSpeedFormatted = primarySpeedKmh != null
        ? '${(useMetricUnits ? primarySpeedKmh : WorkoutFormatters.kmhToMph(primarySpeedKmh)).toStringAsFixed(1)} $speedUnit'
        : '--';

    // Moving Pace: ONLY when explicitly supported by aligned moving coverage.
    final bool hasSupportedMovingPace =
        !isMalformed &&
        coverage != null &&
        (coverage.metricAvailability.movingPace ==
                MetricAvailabilityStatus.available ||
            coverage.metricAvailability.movingPace ==
                MetricAvailabilityStatus.partialEstimate) &&
        coverage.distanceTimeAlignment !=
            DistanceTimeAlignment.unalignedPartialOrAggregate &&
        coverage.distanceTimeAlignment != DistanceTimeAlignment.notApplicable &&
        supportedMovingSec != null &&
        supportedMovingSec > 0 &&
        displayDistanceKm > 0;
    final movingPace = hasSupportedMovingPace
        ? WorkoutFormatters.formatPaceFromDistanceAndDuration(
            distanceKm: displayDistanceKm,
            durationSec: 0,
            elapsedActiveMs: coverage.supportedMovingMs,
            useMetric: useMetricUnits,
          )
        : '--';

    final calorieDisplay = SavedCalorieProjection.resolve(
      workout,
      proof: LocalCalorieProofStore.resolveForWorkout(workout),
    );

    final maxSpeedKmh = isMalformed
        ? null
        : ScientificResultMetadata.validatedMetric(
            workout.routeMatchMetricsJson,
            'max_validated_speed_kmh',
          );
    // Steps and standardized Cadence (SPM)
    final showSteps = _hasSteps(workout.activityType) && workout.steps > 0;
    final observedSensorSteps = kFieldBenchmarkMode
        ? ScientificResultMetadata.observedSensorSteps(
            workout.routeMatchMetricsJson,
          )
        : null;
    final cadenceSpm = isMalformed
        ? null
        : ScientificResultMetadata.supportedCadence(
                workout.routeMatchMetricsJson,
              )?.round() ??
              WorkoutFormatters.computeAverageCadenceSpm(
                activityType: workout.activityType,
                steps: workout.steps,
                supportedMovingSec: supportedMovingSec,
                cadenceAvailability: coverage?.metricAvailability.cadence,
                isCoverageMalformed: isMalformed,
              );

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: 21,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header of unified list
          Row(
            children: [
              Icon(Icons.analytics_outlined, size: 16, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isVi ? 'Thông số chi tiết' : 'Workout telemetry',
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.primary,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1. Quãng đường
          _TelemetryRow(
            icon: Icons.straighten_rounded,
            label: isVi ? 'Quãng đường' : 'Distance',
            value: formattedDistance,
            colors: colors,
            isHighlighted: true,
          ),
          _divider(colors),

          // 2. Thời gian
          _TelemetryRow(
            icon: Icons.timer_outlined,
            label: isVi ? 'Thời gian' : 'Duration',
            value: durationFormatted,
            colors: colors,
            isHighlighted: true,
          ),
          _divider(colors),

          // 3. Pace TB (hoặc Tốc độ TB với đạp xe)
          _TelemetryRow(
            icon: Icons.speed_rounded,
            label: isCycling
                ? (isVi ? 'Tốc độ TB' : 'Avg Speed')
                : (isVi ? 'Nhịp độ TB' : 'Avg Pace'),
            value: isCycling ? avgSpeedFormatted : avgPace,
            colors: colors,
            isHighlighted: true,
          ),
          _divider(colors),

          if (maxSpeedKmh != null) ...[
            _TelemetryRow(
              icon: Icons.speed_rounded,
              label: isVi ? 'Tốc độ tối đa' : 'Max speed',
              value:
                  '${(useMetricUnits ? maxSpeedKmh : WorkoutFormatters.kmhToMph(maxSpeedKmh)).toStringAsFixed(1)} ${useMetricUnits ? 'km/h' : 'mph'}',
              colors: colors,
              isHighlighted: true,
            ),
            _divider(colors),
          ],
          // 4. Calo tiêu thụ
          _TelemetryRow(
            icon: Icons.local_fire_department_outlined,
            label: isVi ? 'Calo' : 'Calories',
            value: calorieDisplay.format(),
            subtitle: calorieDisplay.subtitle(isVi: isVi),
            semanticsLabel: calorieDisplay.semantics(isVi: isVi),
            colors: colors,
            isHighlighted: true,
          ),

          // 5. Số bước (nếu có)
          if (showSteps) ...[
            _divider(colors),
            _TelemetryRow(
              icon: Icons.directions_walk_rounded,
              label: isVi ? 'Số bước' : 'Steps',
              value:
                  '${_formatSteps(workout.steps)} ${isVi ? "bước" : "steps"}',
              colors: colors,
              isHighlighted: true,
            ),
            if (observedSensorSteps != null &&
                observedSensorSteps >= workout.steps) ...[
              _divider(colors),
              _TelemetryRow(
                icon: Icons.sensors_rounded,
                label: isVi ? 'Bước cảm biến' : 'Sensor steps',
                value: _formatSteps(observedSensorSteps),
                colors: colors,
              ),
            ],
            _divider(colors),
            _TelemetryRow(
              icon: Icons.timer_3_rounded,
              label: isVi ? 'Nhịp bước' : 'Cadence',
              value: cadenceSpm != null ? '$cadenceSpm spm' : '--',
              colors: colors,
              isHighlighted: cadenceSpm != null,
            ),
          ],

          _divider(colors),

          // 6. Pace di chuyển (nếu không phải cycling)
          if (!isCycling) ...[
            _TelemetryRow(
              icon: Icons.directions_run_rounded,
              label: isVi ? 'Nhịp độ di chuyển' : 'Moving Pace',
              value: movingPace,
              colors: colors,
            ),
            _divider(colors),
          ],

          // 7. Thời gian di chuyển
          _TelemetryRow(
            icon: Icons.play_circle_outline_rounded,
            label: isVi ? 'Thời gian di chuyển' : 'Moving Time',
            value: movingTimeFormatted,
            colors: colors,
          ),
          _divider(colors),

          // 8. Thời gian đứng yên (chỉ từ confirmed_stationary_ms)
          _TelemetryRow(
            icon: Icons.pause_circle_outline_rounded,
            label: AppTranslations.get('stationary_time', currentLang),
            value: stationaryTimeFormatted,
            colors: colors,
          ),
          _divider(colors),

          // 10. Giờ bắt đầu
          _TelemetryRow(
            icon: Icons.login_rounded,
            label: isVi ? 'Bắt đầu' : 'Started',
            value: DateFormat('HH:mm:ss').format(workout.startedAt.toLocal()),
            colors: colors,
          ),
          _divider(colors),

          // 11. Giờ kết thúc
          _TelemetryRow(
            icon: Icons.logout_rounded,
            label: isVi ? 'Kết thúc' : 'Finished',
            value: DateFormat('HH:mm:ss').format(workout.endedAt.toLocal()),
            colors: colors,
          ),
          _divider(colors),

          // 12. Ngày lưu
          _TelemetryRow(
            icon: Icons.save_outlined,
            label: isVi ? 'Đã lưu' : 'Saved',
            value: DateFormat(
              'dd/MM/yyyy HH:mm',
            ).format(workout.createdAt.toLocal()),
            colors: colors,
          ),
        ],
      ),
    );
  }

  Widget _divider(KineticColors colors) => Divider(
    height: 18,
    thickness: 0.8,
    color: colors.borderSubtle.withValues(alpha: 0.6),
  );
}

class _TelemetryRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final KineticColors colors;
  final bool isHighlighted;
  final String? subtitle;
  final String? semanticsLabel;

  const _TelemetryRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.colors,
    this.isHighlighted = false,
    this.subtitle,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final valueWidget = Text(
      value,
      textAlign: TextAlign.end,
      style: KineticTypography.label.copyWith(
        color: isHighlighted ? colors.primary : colors.textPrimary,
        fontWeight: FontWeight.w800,
        fontFeatures: KineticTypography.tabularFigures,
      ),
    );
    final labelWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: KineticTypography.label.copyWith(
            color: isHighlighted ? colors.textPrimary : colors.textMuted,
            fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle!,
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textSecondary,
            ),
          ),
      ],
    );
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    return Semantics(
      container: semanticsLabel != null,
      excludeSemantics: semanticsLabel != null,
      label: semanticsLabel,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: isHighlighted ? colors.primary : colors.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: largeText
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [labelWidget, valueWidget],
                  )
                : Row(
                    children: [
                      Expanded(child: labelWidget),
                      const SizedBox(width: 10),
                      Flexible(child: valueWidget),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
