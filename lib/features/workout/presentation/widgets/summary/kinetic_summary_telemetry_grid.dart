import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_cell.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticSummaryTelemetryGrid extends StatelessWidget {
  const KineticSummaryTelemetryGrid({
    super.key,
    required this.activityType,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.avgSpeedKmh,
    this.distanceKm,
    this.maxSpeedKmh,
    this.supportedCadenceSpm,
    this.sensorObservedSteps,
    double? effectivePaceSecPerKm,
    this.coverage,
    this.isCoverageMalformed = false,
    this.usesRecordedGpsDistance = false,
    required this.calories,
    required this.steps,
    required this.useMetricUnits,
    required this.currentLang,
    this.snapshot,
    this.heroHeader,
  });

  final String activityType;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double avgSpeedKmh;
  final double? distanceKm;
  final double? maxSpeedKmh;
  final double? supportedCadenceSpm;
  final int? sensorObservedSteps;
  final MeasurementCoverage? coverage;
  final bool isCoverageMalformed;
  final bool usesRecordedGpsDistance;
  final int calories;
  final int steps;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final WorkoutTelemetrySnapshot? snapshot;
  final Widget? heroHeader;

  WorkoutTelemetrySnapshot _resolveSnapshot() =>
      snapshot ??
      WorkoutTelemetryResolver.resolve(
        activityType: activityType,
        durationSeconds: durationSeconds,
        movingTimeSeconds: movingTimeSeconds,
        avgSpeedKmh: avgSpeedKmh,
        distanceKm: distanceKm,
        maxSpeedKmh: maxSpeedKmh,
        supportedCadenceSpm: supportedCadenceSpm,
        sensorObservedSteps: sensorObservedSteps,
        coverage: coverage,
        isCoverageMalformed: isCoverageMalformed,
        usesRecordedGpsDistance: usesRecordedGpsDistance,
        allowLegacyZeroCalories: true,
        caloriesKcal: calories.toDouble(),
        steps: steps,
        useMetricUnits: useMetricUnits,
        currentLang: currentLang,
      );

  Widget _buildDurationCell(WorkoutTelemetrySnapshot data, bool isVi) =>
      KineticTelemetryMetricCell(
        label: isVi ? 'Thời gian di chuyển' : 'Moving time',
        value: data.movingTimeFormatted,
        icon: BladeIconName.clock,
        subtitle: data.elapsedSubtitle,
        currentLang: currentLang,
      );

  Widget _buildFourthCell(WorkoutTelemetrySnapshot data, bool isVi) {
    if (!data.isCycling) {
      return KineticTelemetryMetricCell(
        label: isVi ? 'Số bước' : 'Steps',
        value: data.stepsValue,
        unit: data.stepsUnit,
        icon: BladeIconName.walk,
        subtitle: [data.cadenceSubtitle, ?data.sensorStepsSubtitle].join(' · '),
        currentLang: currentLang,
      );
    }
    if (data.hasMeasuredMaxSpeed) {
      return KineticTelemetryMetricCell(
        label: isVi ? 'Vận tốc tối đa' : 'Max speed',
        value: data.maxSpeedValue,
        unit: data.maxSpeedUnit,
        icon: BladeIconName.pulse,
        currentLang: currentLang,
      );
    }
    return KineticTelemetryMetricCell(
      label: isVi ? 'Vận tốc tối đa' : 'Max speed',
      value: kMissingMetricSymbol,
      icon: BladeIconName.pulse,
      subtitle: AppTranslations.get('metric_unavailable', currentLang),
      currentLang: currentLang,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isVi = currentLang == AppLanguage.vi;
    final data = _resolveSnapshot();
    final hairlineColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final borderSide = BorderSide(
      color: hairlineColor,
      width: highContrast ? 1.0 : 0.5,
    );

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (heroHeader != null) ...[
            heroHeader!,
            KineticHairline(color: hairlineColor, thickness: borderSide.width),
          ],
          Table(
            border: TableBorder.symmetric(inside: borderSide),
            defaultVerticalAlignment: TableCellVerticalAlignment.top,
            children: [
              TableRow(
                children: [
                  _buildDurationCell(data, isVi),
                  KineticTelemetryMetricCell(
                    label: data.primaryRateLabel,
                    value: data.primaryRateValue,
                    unit: data.primaryRateUnit,
                    icon: BladeIconName.pulse,
                    currentLang: currentLang,
                  ),
                ],
              ),
              TableRow(
                children: [
                  KineticTelemetryMetricCell(
                    label: isVi ? 'Calo' : 'Calories',
                    value: data.caloriesValue,
                    unit: data.caloriesUnit,
                    icon: BladeIconName.flame,
                    subtitle: data.caloriesSubtitle,
                    currentLang: currentLang,
                  ),
                  _buildFourthCell(data, isVi),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
