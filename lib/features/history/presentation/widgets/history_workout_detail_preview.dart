import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_card_formatter.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_detail_preview_header.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/history_telemetry_metric_cell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/details/workout_details_screen.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class HistoryWorkoutDetailPreview extends StatelessWidget {
  final WorkoutSession? workout;
  final HistoryCoverageCache coverageCache;
  final bool useMetricUnits;
  final AppLanguage currentLang;

  const HistoryWorkoutDetailPreview({
    super.key,
    required this.workout,
    required this.coverageCache,
    required this.useMetricUnits,
    required this.currentLang,
  });

  String _semanticMetric(String label, String display, String unavailable) {
    final spoken = display == '—' ? unavailable : display;
    return '$label: $spoken';
  }

  String _resolveRateLabel(bool isCycling, bool isVi) {
    if (isCycling) {
      return isVi ? 'Tốc độ TB' : 'Avg speed';
    }
    return isVi ? 'Nhịp độ TB' : 'Avg pace';
  }

  Widget _buildMetricRows({
    required KineticColors colors,
    required bool isVi,
    required WorkoutSession session,
    required HistoryCardMetrics metrics,
    required TextStyle valueStyle,
  }) {
    final unavailable = formatHistoryUnavailableText(currentLang);
    final calories = coverageCache.displayCalories(session);
    final caloriesText = calories == null
        ? '—'
        : WorkoutFormatters.formatCalories(calories.round());
    final rateLabel = _resolveRateLabel(metrics.isCycling, isVi);
    final rateDisplay = metrics.paceSpeedLabel == '--'
        ? '—'
        : metrics.paceSpeedLabel;
    final durationLabel = isVi ? 'Thời lượng' : 'Duration';
    final caloriesLabel = isVi ? 'Calo' : 'Calories';
    final splitText = WorkoutFormatters.formatSplitCount(
      session.lapSplits.length,
      currentLang,
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: HistoryCompactMetricCell(
                icon: BladeIconName.clock,
                iconColor: colors.secondary,
                label: durationLabel,
                semanticLabel: '$durationLabel: ${metrics.durationLabel}',
                valueChild: Text(
                  metrics.durationLabel,
                  maxLines: 1,
                  style: valueStyle,
                ),
              ),
            ),
            const SizedBox(width: KineticTokens.spaceXS),
            Expanded(
              child: HistoryCompactMetricCell(
                icon: BladeIconName.bolt,
                iconColor: colors.primary,
                label: rateLabel,
                semanticLabel: _semanticMetric(
                  rateLabel,
                  rateDisplay,
                  unavailable,
                ),
                valueChild: Text(rateDisplay, maxLines: 1, style: valueStyle),
              ),
            ),
          ],
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        Row(
          children: [
            Expanded(
              child: HistoryCompactMetricCell(
                icon: BladeIconName.flame,
                iconColor: colors.tertiary,
                label: caloriesLabel,
                semanticLabel: _semanticMetric(
                  caloriesLabel,
                  caloriesText,
                  unavailable,
                ),
                valueChild: Text(caloriesText, maxLines: 1, style: valueStyle),
              ),
            ),
            if (session.lapSplits.isNotEmpty) ...[
              const SizedBox(width: KineticTokens.spaceXS),
              Expanded(
                child: HistoryCompactMetricCell(
                  icon: BladeIconName.flag,
                  iconColor: colors.primary,
                  label: isVi ? 'Chặng' : 'Splits',
                  semanticLabel: splitText,
                  valueChild: Text(splitText, maxLines: 1, style: valueStyle),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  void _openFullDetails(BuildContext context, WorkoutSession session) {
    Navigator.of(context).push(
      buildKineticAdaptiveRoute(
        context,
        (_) => WorkoutDetailsScreen(
          workoutId: session.id,
          initialWorkout: session,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final session = workout;
    if (session == null) {
      return HistoryDetailPreviewEmpty(isVi: isVi);
    }
    final platform = Theme.of(context).platform;
    final metrics = formatHistoryCardMetrics(
      workout: session,
      useMetricUnits: useMetricUnits,
      currentLang: currentLang,
      measurement: coverageCache.resolve(session),
    );
    final distanceSummary = metrics.hasDistance
        ? WorkoutFormatters.formatDistance(
            session.distanceKm,
            useMetric: useMetricUnits,
            decimals: 2,
          )
        : '—';
    final distanceLabel = isVi ? 'Quãng đường' : 'Distance';
    final unavailable = formatHistoryUnavailableText(currentLang);
    final valueStyle = KineticTypography.tabular(
      KineticTypography.headlineSmall.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusHero,
      padding: const EdgeInsets.all(KineticTokens.spaceLG),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          HistoryDetailPreviewHeader(
            metrics: metrics,
            startedAt: session.startedAt,
            currentLang: currentLang,
            platform: platform,
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          Semantics(
            label: _semanticMetric(distanceLabel, distanceSummary, unavailable),
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                distanceSummary,
                maxLines: 1,
                style: KineticTypography.tabular(
                  KineticTypography.displayLarge.copyWith(
                    color: colors.textPrimary,
                  ),
                  platform: platform,
                ),
              ),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          const KineticHairline(),
          const SizedBox(height: KineticTokens.spaceMD),
          _buildMetricRows(
            colors: colors,
            isVi: isVi,
            session: session,
            metrics: metrics,
            valueStyle: valueStyle,
          ),
          const SizedBox(height: KineticTokens.spaceLG),
          KineticButton(
            label: isVi ? 'Xem chi tiết đầy đủ' : 'Open full details',
            icon: BladeIcon.iconDataFor(BladeIconName.arrow),
            isFullWidth: true,
            onPressed: () => _openFullDetails(context, session),
          ),
        ],
      ),
    );
  }
}
