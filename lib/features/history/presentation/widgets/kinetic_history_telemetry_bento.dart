import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_telemetry_metric_cell.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class HistorySummaryData {
  final int workouts;
  final double distanceKm;
  final int durationSec;
  final double? calories;
  final bool caloriesEstimated;
  final int missingCalorieWorkouts;
  final int subOneCalorieWorkouts;
  final bool singleWorkoutLessThanOne;
  final int? elapsedActiveMs;
  final bool hasPace;
  final bool hasSpeed;
  final bool? hasDistance;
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
    this.hasSpeed = true,
    this.hasDistance,
    required this.steps,
  });

  bool get caloriesPartial =>
      calories != null && (caloriesEstimated || missingCalorieWorkouts > 0);

  String get caloriesText {
    final value = calories;
    if (value == null) return '—';
    if (singleWorkoutLessThanOne) return '<1 kcal';
    if (value < 1 && subOneCalorieWorkouts > 0) {
      return '${value.round()} kcal';
    }
    if (value > 0 && value < 1) return '<1 kcal';
    final prefix =
        caloriesEstimated &&
            missingCalorieWorkouts == 0 &&
            subOneCalorieWorkouts == 0
        ? '~'
        : '';
    return '$prefix${WorkoutFormatters.formatCalories(value.round())}';
  }

  String? caloriesQualifier(bool isVi) {
    final unavailable = calories == null;
    if (unavailable) {
      return isVi ? 'Chưa có dữ liệu' : 'Unavailable';
    }
    if (singleWorkoutLessThanOne && missingCalorieWorkouts == 0) {
      return caloriesEstimated
          ? (isVi
                ? 'Ước tính một phần, dưới 1 kcal'
                : 'Partial estimate, less than 1 kcal')
          : (isVi ? 'Dưới 1 kcal' : 'Less than 1 kcal');
    }
    if (caloriesEstimated ||
        subOneCalorieWorkouts > 0 ||
        missingCalorieWorkouts > 0) {
      var text = isVi ? 'Tổng một phần' : 'Partial total';
      if (missingCalorieWorkouts > 0) {
        text += isVi
            ? ' · $missingCalorieWorkouts chưa có dữ liệu'
            : ' · $missingCalorieWorkouts unavailable';
      }
      if (subOneCalorieWorkouts > 0) {
        final countLabel = isVi
            ? '$subOneCalorieWorkouts buổi'
            : '$subOneCalorieWorkouts ${subOneCalorieWorkouts == 1 ? 'workout' : 'workouts'}';
        text += isVi
            ? ' · gồm $countLabel <1 kcal'
            : ' · includes $countLabel <1 kcal';
      }
      return text;
    }
    return null;
  }
}

class KineticHistoryTelemetryBento extends StatelessWidget {
  final HistorySummaryData summary;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool showCountPill;
  final String activityFilter;
  final String? rangeCaption;

  const KineticHistoryTelemetryBento({
    super.key,
    required this.summary,
    required this.useMetricUnits,
    required this.currentLang,
    this.showCountPill = true,
    this.activityFilter = 'all',
    this.rangeCaption,
  });

  (String, String) _resolveCyclingRate(bool isVi) {
    final label = isVi ? 'Tốc độ TB' : 'Avg speed';
    if (!summary.hasSpeed) {
      return (label, '—');
    }
    final speedKmh = WorkoutFormatters.computePrimaryAvgSpeedKmh(
      distanceKm: summary.distanceKm,
      elapsedActiveSec: summary.durationSec,
      elapsedActiveMs: summary.elapsedActiveMs,
    );
    if (speedKmh == null) {
      return (label, '—');
    }
    return (
      label,
      formatHistorySpeed(speedKmh, useMetricUnits: useMetricUnits),
    );
  }

  (String, String) _resolveRateSummary(bool isVi) {
    if (activityFilter.toLowerCase() == 'cycling') {
      return _resolveCyclingRate(isVi);
    }
    final label = isVi ? 'Nhịp độ TB' : 'Avg pace';
    if (!summary.hasPace) {
      return (label, '—');
    }
    final raw = WorkoutFormatters.formatPaceFromDistanceAndDuration(
      distanceKm: summary.distanceKm,
      durationSec: summary.durationSec,
      elapsedActiveMs: summary.elapsedActiveMs,
      useMetric: useMetricUnits,
    );
    return (label, raw == '--' ? '—' : raw);
  }

  String _formatCountPillText(bool isVi) {
    final unit = isVi
        ? 'hoạt động'
        : formatHistoryEnglishWorkoutWord(summary.workouts);
    return '${summary.workouts} $unit';
  }

  String _formatCaloriesSemantics(bool isVi, String unavailable) {
    final calories = summary.calories;
    if (calories == null) {
      return isVi
          ? 'Tổng calo: $unavailable'
          : 'Total calories: $unavailable';
    }
    final singleSub = summary.singleWorkoutLessThanOne;
    final missing = summary.missingCalorieWorkouts;
    final countSub = summary.subOneCalorieWorkouts;
    final partial = summary.caloriesEstimated;
    if (singleSub && missing == 0) {
      return isVi
          ? 'Tổng calo: dưới 1 kilocalo${partial ? ', ước tính một phần' : ''}'
          : 'Total calories: less than 1 kilocalorie${partial ? ', partial estimate' : ''}';
    }
    final total = calories.round();
    final approx = partial && missing == 0 && countSub == 0;
    var semantics = singleSub
        ? (isVi
              ? 'Tổng calo: dưới 1 kilocalo'
              : 'Total calories: less than 1 kilocalorie')
        : (isVi
              ? 'Tổng calo: ${approx ? 'khoảng ' : ''}$total kilocalo'
              : 'Total calories: ${approx ? 'about ' : ''}$total kilocalories');
    final qualifier = summary.caloriesQualifier(isVi);
    if (qualifier != null) {
      semantics += '. ${isVi ? 'Tổng một phần' : 'Partial total'}';
      if (missing > 0) {
        semantics += isVi
            ? ', $missing chưa có dữ liệu'
            : ', $missing unavailable';
      }
      if (countSub > 0) {
        final countLabel = isVi
            ? '$countSub buổi'
            : '$countSub ${countSub == 1 ? 'workout' : 'workouts'}';
        semantics += isVi
            ? ', gồm $countLabel dưới 1 kilocalo'
            : ', includes $countLabel less than 1 kilocalorie';
      }
    }
    return semantics;
  }

  String _formatDistanceSemantics({
    required String label,
    required bool hasDistance,
    required double displayDistance,
    required String unitLower,
    required String unavailable,
  }) {
    if (!hasDistance) {
      return '$label: $unavailable';
    }
    return '$label: ${displayDistance.toStringAsFixed(1)} $unitLower';
  }

  Widget _buildHeader(
    BuildContext context,
    KineticColors colors,
    bool isVi,
    TargetPlatform platform,
  ) {
    final caption = rangeCaption;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isVi ? 'Tổng quan giai đoạn' : 'Period summary',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.cardEyebrowOf(
                  colors,
                  color: colors.textSecondary,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            if (showCountPill) ...[
              const SizedBox(width: KineticTokens.spaceXS),
              Flexible(
                flex: 0,
                child: HistoryBentoCountPill(
                  text: _formatCountPillText(isVi),
                  platform: platform,
                ),
              ),
            ],
          ],
        ),
        if (caption != null && caption.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.tabular(
              KineticTypography.caption.copyWith(color: colors.textSecondary),
              platform: platform,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRightMetricsColumn(
    KineticColors colors,
    bool isVi,
    String unavailable,
    TextStyle valueStyle,
  ) {
    final durationLabel = isVi ? 'Thời lượng' : 'Duration';
    final durationStr = formatHistoryDuration(summary.durationSec);
    return Column(
      children: [
        HistoryCompactMetricCell(
          icon: BladeIconName.clock,
          iconColor: colors.secondary,
          label: durationLabel,
          semanticLabel: '$durationLabel: $durationStr',
          valueChild: Text(durationStr, maxLines: 1, style: valueStyle),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        HistoryCompactMetricCell(
          icon: BladeIconName.flame,
          iconColor: colors.tertiary,
          label: isVi ? 'Calo' : 'Calories',
          semanticLabel: _formatCaloriesSemantics(isVi, unavailable),
          valueChild: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(summary.caloriesText, maxLines: 1, style: valueStyle),
              if (summary.caloriesQualifier(isVi) case final qualifier?)
                Text(
                  qualifier,
                  maxLines: 2,
                  style: KineticTypography.caption.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final platform = Theme.of(context).platform;
    final unavailable = formatHistoryUnavailableText(currentLang);
    final unitLower = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    );
    final hasDistance =
        summary.distanceKm.isFinite &&
        (summary.hasDistance ?? summary.distanceKm > 0);
    final displayDistance = useMetricUnits
        ? summary.distanceKm
        : WorkoutFormatters.kmToMi(summary.distanceKm);
    final (rateLabel, rateValue) = _resolveRateSummary(isVi);
    final distanceLabel = isVi ? 'Quãng đường' : 'Distance';
    final valueStyle = KineticTypography.tabular(
      KineticTypography.label.copyWith(
        color: colors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );
    final rateSemantic = rateValue == '—'
        ? '$rateLabel: $unavailable'
        : '$rateLabel: $rateValue';

    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      borderRadius: KineticTokens.radiusCardLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(context, colors, isVi, platform),
          const SizedBox(height: KineticTokens.spaceSM),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: HistoryHeroDistanceCell(
                    label: distanceLabel,
                    displayDistance: displayDistance,
                    unit: unitLower.toUpperCase(),
                    hasDistance: hasDistance,
                    semanticLabel: _formatDistanceSemantics(
                      label: distanceLabel,
                      hasDistance: hasDistance,
                      displayDistance: displayDistance,
                      unitLower: unitLower,
                      unavailable: unavailable,
                    ),
                  ),
                ),
                const SizedBox(width: KineticTokens.spaceXS),
                Expanded(
                  flex: 5,
                  child: _buildRightMetricsColumn(
                    colors,
                    isVi,
                    unavailable,
                    valueStyle,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          HistoryPaceSummaryStrip(
            label: rateLabel,
            value: rateValue,
            semanticLabel: rateSemantic,
          ),
        ],
      ),
    );
  }
}
