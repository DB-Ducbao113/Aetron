import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class HistorySummaryData {
  final int workouts;
  final double distanceKm;
  final int durationSec;
  final int? calories;
  final bool caloriesEstimated;
  final int missingCalorieWorkouts;
  final int subOneCalorieWorkouts;
  final bool singleWorkoutLessThanOne;
  final int? elapsedActiveMs;
  final bool hasPace;
  final int steps;

  const HistorySummaryData({
    required this.workouts,
    required this.distanceKm,
    required this.durationSec,
    required this.calories,
    this.caloriesEstimated = false,
    this.missingCalorieWorkouts = 0,
    this.subOneCalorieWorkouts = 0,
    this.singleWorkoutLessThanOne = false,
    this.elapsedActiveMs,
    this.hasPace = true,
    required this.steps,
  });
}

class KineticHistoryTelemetryBento extends StatelessWidget {
  final HistorySummaryData summary;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  const KineticHistoryTelemetryBento({
    super.key,
    required this.summary,
    required this.useMetricUnits,
    required this.currentLang,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final durationStr = WorkoutFormatters.formatDurationFromSeconds(
      summary.durationSec,
    );
    final unit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    ).toUpperCase();
    final avgPaceStr = summary.hasPace
        ? WorkoutFormatters.formatPaceFromDistanceAndDuration(
            distanceKm: summary.distanceKm,
            durationSec: summary.durationSec,
            elapsedActiveMs: summary.elapsedActiveMs,
            useMetric: useMetricUnits,
          )
        : '—';
    final innerFill = colors.isDark
        ? const Color(0x28314B6B)
        : const Color(0x66FFFFFF);
    final innerBorder = colors.isDark
        ? const Color(0x38B6DCFF)
        : Colors.white.withValues(alpha: 0.85);
    final decoration = BoxDecoration(
      color: innerFill,
      borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
      border: Border.all(color: innerBorder),
    );
    final largeText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    final distanceValue = KineticCountUp(
      value: useMetricUnits
          ? summary.distanceKm
          : WorkoutFormatters.kmToMi(summary.distanceKm),
      decimals: 1,
      style: KineticTypography.metricMedium.copyWith(color: colors.textPrimary),
    );
    final distanceUnit = Text(
      unit,
      style: KineticTypography.label.copyWith(
        color: colors.primary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );

    final distance = Container(
      padding: const EdgeInsets.all(KineticTokens.spaceSM),
      decoration: decoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.route_rounded, size: 14, color: colors.primary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  isVi ? 'Quãng đường' : 'Distance',
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textMuted,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          if (largeText)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [distanceValue, distanceUnit],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(child: distanceValue),
                const SizedBox(width: 4),
                distanceUnit,
              ],
            ),
        ],
      ),
    );
    final duration = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: KineticTokens.spaceSM,
        vertical: 10,
      ),
      decoration: decoration,
      child: Row(
        children: [
          Icon(Icons.timer_rounded, size: 14, color: colors.secondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              durationStr,
              style: KineticTypography.label.copyWith(
                color: colors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    final countSub = summary.subOneCalorieWorkouts;
    final unavailable = summary.calories == null;
    final singleSub = summary.singleWorkoutLessThanOne;
    final partial = summary.caloriesEstimated;
    final missing = summary.missingCalorieWorkouts;
    final total = summary.calories ?? 0;
    final countLabel = isVi
        ? '$countSub buổi'
        : '$countSub ${countSub == 1 ? 'workout' : 'workouts'}';
    String? qualifier;
    if (unavailable) {
      qualifier = isVi ? 'Chưa có dữ liệu' : 'Unavailable';
    } else if (singleSub && missing == 0) {
      qualifier = partial
          ? (isVi
                ? 'Ước tính một phần, dưới 1 kcal'
                : 'Partial estimate, less than 1 kcal')
          : (isVi ? 'Dưới 1 kcal' : 'Less than 1 kcal');
    } else if (partial || countSub > 0 || missing > 0) {
      qualifier = isVi ? 'Tổng một phần' : 'Partial total';
      if (missing > 0) {
        qualifier += isVi
            ? ' · $missing chưa có dữ liệu'
            : ' · $missing unavailable';
      }
      if (countSub > 0) {
        qualifier += isVi
            ? ' · gồm $countLabel <1 kcal'
            : ' · includes $countLabel <1 kcal';
      }
    }
    final displayValue = unavailable
        ? '—'
        : singleSub
        ? '<1 kcal'
        : '${partial && missing == 0 && countSub == 0 ? '~' : ''}$total kcal';
    String semantics;
    if (unavailable) {
      semantics = isVi
          ? 'Tổng calo: chưa có dữ liệu'
          : 'Total calories: unavailable';
    } else if (singleSub && missing == 0) {
      semantics = isVi
          ? 'Tổng calo: dưới 1 kilocalo${partial ? ', ước tính một phần' : ''}'
          : 'Total calories: less than 1 kilocalorie${partial ? ', partial estimate' : ''}';
    } else {
      final approx = partial && missing == 0 && countSub == 0;
      semantics = singleSub
          ? (isVi
                ? 'Tổng calo: dưới 1 kilocalo'
                : 'Total calories: less than 1 kilocalorie')
          : (isVi
                ? 'Tổng calo: ${approx ? 'khoảng ' : ''}$total kilocalo'
                : 'Total calories: ${approx ? 'about ' : ''}$total kilocalories');
      if (qualifier != null) {
        semantics += '. ${isVi ? 'Tổng một phần' : 'Partial total'}';
        if (missing > 0) {
          semantics += isVi
              ? ', $missing chưa có dữ liệu'
              : ', $missing unavailable';
        }
        if (countSub > 0) {
          semantics += isVi
              ? ', gồm $countLabel dưới 1 kilocalo'
              : ', includes $countLabel less than 1 kilocalorie';
        }
      }
    }
    final energy = Semantics(
      container: true,
      excludeSemantics: true,
      label: semantics,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceSM,
          vertical: 10,
        ),
        decoration: decoration,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              size: 14,
              color: colors.tertiary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayValue,
                    style: KineticTypography.label.copyWith(
                      color: colors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (qualifier != null)
                    Text(
                      qualifier,
                      style: KineticTypography.bodySmall.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return KineticCard(
      useLiquidGlass: true,
      padding: const EdgeInsets.all(17),
      borderRadius: 21,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 210 || largeText;
          final title = Text(
            isVi ? 'Tổng quan giai đoạn' : 'Period telemetry matrix',
            style: KineticTypography.cardEyebrowOf(colors),
          );
          final count = Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: innerFill,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: Border.all(color: innerBorder),
            ),
            child: Text(
              '${summary.workouts} ${isVi ? 'hoạt động' : (summary.workouts == 1 ? 'workout' : 'workouts')}',
              style: KineticTypography.unitLabel.copyWith(
                color: colors.textSecondary,
                fontSize: 10.5,
                letterSpacing: 0.2,
              ),
            ),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (largeText)
                Wrap(
                  spacing: KineticTokens.spaceXS,
                  runSpacing: KineticTokens.spaceXS,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [title, count],
                )
              else
                Row(
                  children: [
                    Expanded(child: title),
                    const SizedBox(width: KineticTokens.spaceXS),
                    Flexible(child: count),
                  ],
                ),
              const SizedBox(height: KineticTokens.spaceMD),
              if (stacked)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    distance,
                    const SizedBox(height: KineticTokens.spaceXS),
                    duration,
                    const SizedBox(height: 6),
                    energy,
                  ],
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: distance),
                    const SizedBox(width: KineticTokens.spaceXS),
                    Expanded(
                      child: Column(
                        children: [duration, const SizedBox(height: 6), energy],
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: KineticTokens.spaceXS),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: KineticTokens.spaceSM,
                  vertical: 9,
                ),
                decoration: decoration,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: KineticTokens.spaceXS,
                  runSpacing: KineticTokens.spaceXS,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth:
                            constraints.maxWidth - 2 * KineticTokens.spaceSM,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.speed_rounded,
                            size: 13,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isVi ? 'Nhịp độ trung bình:' : 'Average pace:',
                              style: KineticTypography.bodySmall.copyWith(
                                color: colors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      avgPaceStr,
                      style: KineticTypography.label.copyWith(
                        color: colors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
