import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticSummaryTelemetryGrid extends StatelessWidget {
  final String activityType;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double avgSpeedKmh;
  final double? distanceKm;
  final double? maxSpeedKmh;
  final double? supportedCadenceSpm;
  final double? effectivePaceSecPerKm;
  final MeasurementCoverage? coverage;
  final bool isCoverageMalformed;
  final int calories;
  final int steps;
  final int? sensorObservedSteps;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  const KineticSummaryTelemetryGrid({
    super.key,
    required this.activityType,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.avgSpeedKmh,
    this.distanceKm,
    this.maxSpeedKmh,
    this.supportedCadenceSpm,
    this.effectivePaceSecPerKm,
    this.coverage,
    this.isCoverageMalformed = false,
    required this.calories,
    required this.steps,
    this.sensorObservedSteps,
    required this.useMetricUnits,
    required this.currentLang,
  });

  bool get _isCycling => activityType.toLowerCase() == 'cycling';

  @override
  Widget build(BuildContext context) {
    // Honest Moving vs Elapsed Time — never substitute elapsed durationSeconds
    // when moving support is zero/unavailable.
    final String movingTimeFormatted;
    final double? supportedMovingSec;
    final bool showElapsedSubtitle;
    final totalTimeFormatted = WorkoutFormatters.formatDurationFromSeconds(
      durationSeconds,
    );

    if (isCoverageMalformed) {
      movingTimeFormatted = '--';
      supportedMovingSec = null;
      showElapsedSubtitle = durationSeconds > 0;
    } else if (coverage != null) {
      switch (coverage!.movingAvailability) {
        case MovingAvailability.confirmedZero:
          movingTimeFormatted = '0:00';
          supportedMovingSec = null;
          showElapsedSubtitle = durationSeconds > 0;
        case MovingAvailability.unavailable:
        case MovingAvailability.empty:
        case MovingAvailability.legacyUnspecified:
          movingTimeFormatted = '--';
          supportedMovingSec = null;
          showElapsedSubtitle = durationSeconds > 0;
        case MovingAvailability.complete:
        case MovingAvailability.partial:
          final projectedSec = coverage!
              .toDerivedSeconds(rule: DerivedSecondsRoundingRule.floor)
              .supportedMovingSec;
          if (coverage!.supportedMovingMs > 0) {
            movingTimeFormatted = projectedSec > 0
                ? WorkoutFormatters.formatDurationFromSeconds(projectedSec)
                : '${coverage!.supportedMovingExactSec.toStringAsFixed(1)}s';
            supportedMovingSec = coverage!.supportedMovingExactSec;
            showElapsedSubtitle = durationSeconds > projectedSec;
          } else {
            movingTimeFormatted = '--';
            supportedMovingSec = null;
            showElapsedSubtitle = durationSeconds > 0;
          }
      }
    } else if (movingTimeSeconds > 0) {
      movingTimeFormatted = WorkoutFormatters.formatDurationFromSeconds(
        movingTimeSeconds,
      );
      supportedMovingSec = movingTimeSeconds.toDouble();
      showElapsedSubtitle = durationSeconds > movingTimeSeconds;
    } else {
      movingTimeFormatted = '--';
      supportedMovingSec = null;
      showElapsedSubtitle = durationSeconds > 0;
    }

    // Canonical primary Avg Speed / Avg Pace (elapsed active; never silently
    // overridden by audit effectivePaceSecPerKm).
    final double? primarySpeedKmh;
    if (isCoverageMalformed ||
        coverage?.metricAvailability.avgSpeed ==
            MetricAvailabilityStatus.unavailable ||
        coverage?.metricAvailability.avgSpeed ==
            MetricAvailabilityStatus.notApplicable) {
      primarySpeedKmh = null;
    } else if (distanceKm != null) {
      primarySpeedKmh = WorkoutFormatters.computePrimaryAvgSpeedKmh(
        distanceKm: distanceKm!,
        elapsedActiveSec: durationSeconds,
        coverage: coverage,
      );
    } else if (avgSpeedKmh.isFinite && avgSpeedKmh > 0 && durationSeconds > 0) {
      primarySpeedKmh = avgSpeedKmh;
    } else {
      primarySpeedKmh = null;
    }

    final String primaryPaceSpeedValue;
    final String? primaryPaceSpeedUnit;
    final String paceSpeedLabel;

    if (_isCycling) {
      paceSpeedLabel = currentLang == AppLanguage.vi
          ? 'Tốc độ TB'
          : 'Avg speed';
      if (primarySpeedKmh != null) {
        final speedVal = useMetricUnits
            ? primarySpeedKmh
            : WorkoutFormatters.kmhToMph(primarySpeedKmh);
        primaryPaceSpeedValue = speedVal.toStringAsFixed(1);
        primaryPaceSpeedUnit = WorkoutFormatters.speedUnitLabel(
          useMetric: useMetricUnits,
        );
      } else {
        primaryPaceSpeedValue = '--';
        primaryPaceSpeedUnit = null;
      }
    } else {
      paceSpeedLabel = currentLang == AppLanguage.vi
          ? 'Nhịp độ trung bình'
          : 'Avg pace';
      final double? primaryPaceMinPerKm;
      if (isCoverageMalformed ||
          coverage?.metricAvailability.avgPace ==
              MetricAvailabilityStatus.unavailable ||
          coverage?.metricAvailability.avgPace ==
              MetricAvailabilityStatus.notApplicable) {
        primaryPaceMinPerKm = null;
      } else if (distanceKm != null) {
        primaryPaceMinPerKm = WorkoutFormatters.computePrimaryPaceMinPerKm(
          distanceKm: distanceKm!,
          elapsedActiveSec: durationSeconds,
          coverage: coverage,
        );
      } else if (primarySpeedKmh != null) {
        primaryPaceMinPerKm = 60.0 / primarySpeedKmh;
      } else {
        primaryPaceMinPerKm = null;
      }
      primaryPaceSpeedValue = primaryPaceMinPerKm != null
          ? WorkoutFormatters.formatSplitPace(
              primaryPaceMinPerKm,
              useMetric: useMetricUnits,
            )
          : '--';
      primaryPaceSpeedUnit = null;
    }

    // Calories: honest gross estimate label and availability gating.
    final bool caloriesUnavailable =
        isCoverageMalformed ||
        calories < 0 ||
        (coverage != null &&
            (coverage!.metricAvailability.calories ==
                    MetricAvailabilityStatus.unavailable ||
                coverage!.metricAvailability.calories ==
                    MetricAvailabilityStatus.notApplicable));
    final partialCalories =
        coverage?.metricAvailability.calories ==
        MetricAvailabilityStatus.partialEstimate;
    final caloriesValue = caloriesUnavailable
        ? '--'
        : partialCalories
        ? (calories == 0 ? '<1' : '~$calories')
        : '$calories';
    final caloriesUnit = caloriesUnavailable ? null : 'kcal';
    final caloriesSubtitle = partialCalories
        ? (currentLang == AppLanguage.vi
              ? 'Chỉ phần GPS đủ dữ liệu'
              : 'Supported GPS portion only')
        : AppTranslations.get('est_calories_gross', currentLang);

    // Fourth Tile: Steps + standardized Cadence (Run/Walk) or measured Max Speed (Cycling)
    final String fourthLabel;
    final String fourthValue;
    final String? fourthUnit;
    final BladeIconName fourthIcon;
    final String? fourthSubtitle;

    if (_isCycling) {
      fourthLabel = currentLang == AppLanguage.vi
          ? 'Vận tốc tối đa'
          : 'Max speed';
      fourthIcon = BladeIconName.pulse;
      final hasMeasuredMaxSpeed =
          !isCoverageMalformed &&
          coverage?.metricAvailability.maxSpeed !=
              MetricAvailabilityStatus.unavailable &&
          coverage?.metricAvailability.maxSpeed !=
              MetricAvailabilityStatus.notApplicable &&
          maxSpeedKmh != null &&
          maxSpeedKmh!.isFinite &&
          maxSpeedKmh! > 0;
      if (hasMeasuredMaxSpeed) {
        final dispMax = useMetricUnits
            ? maxSpeedKmh!
            : WorkoutFormatters.kmhToMph(maxSpeedKmh!);
        fourthValue = dispMax.toStringAsFixed(1);
        fourthUnit = WorkoutFormatters.speedUnitLabel(
          useMetric: useMetricUnits,
        );
        fourthSubtitle = null;
      } else {
        fourthValue = '--';
        fourthUnit = null;
        fourthSubtitle = AppTranslations.get('metric_unavailable', currentLang);
      }
    } else {
      fourthLabel = currentLang == AppLanguage.vi
          ? 'Tổng số bước'
          : 'Total steps';
      fourthValue = steps > 0 ? '$steps' : '--';
      fourthUnit = steps > 0
          ? (currentLang == AppLanguage.vi ? 'bước' : 'steps')
          : null;
      fourthIcon = BladeIconName.walk;
      final cadenceSpm = isCoverageMalformed
          ? null
          : supportedCadenceSpm?.round() ??
                WorkoutFormatters.computeAverageCadenceSpm(
                  activityType: activityType,
                  steps: steps,
                  supportedMovingSec: supportedMovingSec,
                  cadenceAvailability: coverage?.metricAvailability.cadence,
                  isCoverageMalformed: isCoverageMalformed,
                );
      if (sensorObservedSteps != null &&
          sensorObservedSteps! >= steps &&
          sensorObservedSteps! > 0) {
        fourthSubtitle = currentLang == AppLanguage.vi
            ? 'Cảm biến: $sensorObservedSteps bước'
            : 'Sensor: $sensorObservedSteps steps';
      } else if (cadenceSpm != null) {
        fourthSubtitle =
            '$cadenceSpm spm ${currentLang == AppLanguage.vi ? 'nhịp bước' : 'cadence'}';
      } else if (steps > 0) {
        fourthSubtitle =
            '${currentLang == AppLanguage.vi ? 'Nhịp bước' : 'Cadence'}: --';
      } else {
        fourthSubtitle = null;
      }
    }

    final colors = context.kinetic;
    final hairline = colors.borderSubtle;

    // V4: flat 2x2 grid — hairline dividers instead of boxed bento cards.
    Widget cell(Widget child) => Expanded(child: child);
    Widget vDivider() => Container(width: 1, color: hairline);
    Widget hDivider() => Container(height: 1, color: hairline);

    return KineticCard(
      useLiquidGlass: true,
      borderRadius: 21,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Moving Time
                cell(
                  _TelemetryCard(
                    label: currentLang == AppLanguage.vi
                        ? 'Thời gian di chuyển'
                        : 'Moving time',
                    value: movingTimeFormatted,
                    unit: null,
                    icon: BladeIconName.clock,
                    subtitle: showElapsedSubtitle
                        ? (currentLang == AppLanguage.vi
                              ? 'Tổng: $totalTimeFormatted'
                              : 'Elapsed: $totalTimeFormatted')
                        : null,
                  ),
                ),
                vDivider(),

                // 2. Pace / Speed
                cell(
                  _TelemetryCard(
                    label: paceSpeedLabel,
                    value: primaryPaceSpeedValue,
                    unit: primaryPaceSpeedUnit,
                    icon: BladeIconName.pulse,
                    subtitle: null,
                  ),
                ),
              ],
            ),
          ),
          hDivider(),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 3. Gross Estimated Calories
                cell(
                  _TelemetryCard(
                    label: currentLang == AppLanguage.vi
                        ? 'Năng lượng'
                        : 'Energy burn',
                    value: caloriesValue,
                    unit: caloriesUnit,
                    icon: BladeIconName.flame,
                    subtitle: caloriesSubtitle,
                  ),
                ),
                vDivider(),

                // 4. Steps / Max speed
                cell(
                  _TelemetryCard(
                    label: fourthLabel,
                    value: fourthValue,
                    unit: fourthUnit,
                    icon: fourthIcon,
                    subtitle: fourthSubtitle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TelemetryCard extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;
  final BladeIconName icon;
  final String? subtitle;

  const _TelemetryCard({
    required this.label,
    required this.value,
    this.unit,
    required this.icon,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    // V4: flat cell — no card chrome; the grid's hairlines do the framing.
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceSM,
        vertical: 14,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textMuted,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              BladeIcon(icon, size: 14, color: colors.textSecondary),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  style: KineticTypography.metricCard.copyWith(
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (unit != null && unit!.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  unit!,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textMuted,
                  ),
                ),
              ],
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: KineticTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
