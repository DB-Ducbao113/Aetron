import 'dart:math' as math;
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticDetailsSplitsCard extends StatelessWidget {
  final List<WorkoutLapSplit> lapSplits;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool showSpeed;

  const KineticDetailsSplitsCard({
    super.key,
    required this.lapSplits,
    required this.useMetricUnits,
    required this.currentLang,
    this.showSpeed = false,
  });

  @override
  Widget build(BuildContext context) {
    if (lapSplits.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = context.kinetic;

    // Identify fastest split
    double minPace = double.infinity;
    double maxPace = 0.0;
    int fastestIndex = -1;

    for (final split in lapSplits) {
      final pace = WorkoutFormatters.splitOrderingPace(split, showSpeed: showSpeed);
      if (pace > 0) {
        if (pace < minPace) {
          minPace = pace;
          fastestIndex = split.index;
        }
        if (pace > maxPace) {
          maxPace = pace;
        }
      }
    }

    final headerCountLabel = useMetricUnits && !showSpeed
        ? '${lapSplits.length} KM'
        : WorkoutFormatters.formatSplitCount(lapSplits.length, currentLang);

    return KineticCard(
      useLiquidGlass: true,
      borderRadius: 21,
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.splitscreen_rounded,
                    size: 15,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    currentLang == AppLanguage.vi ? 'Phân tách cự ly (Splits)' : 'Splits breakdown',
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textPrimary,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              Text(
                headerCountLabel,
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Splits Table
          for (final split in lapSplits) ...[
            _SplitRow(
              split: split,
              isFastest: split.index == fastestIndex,
              minPace: minPace,
              maxPace: maxPace,
              useMetricUnits: useMetricUnits,
              showSpeed: showSpeed,
              colors: colors,
            ),
            if (split != lapSplits.last)
              Divider(
                height: 14,
                thickness: 0.6,
                color: colors.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }
}

class _SplitRow extends StatelessWidget {
  final WorkoutLapSplit split;
  final bool isFastest;
  final double minPace;
  final double maxPace;
  final bool useMetricUnits;
  final bool showSpeed;
  final KineticColors colors;

  const _SplitRow({
    required this.split,
    required this.isFastest,
    required this.minPace,
    required this.maxPace,
    required this.useMetricUnits,
    required this.showSpeed,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final formattedRate = showSpeed
        ? WorkoutFormatters.formatSplitSpeed(split, useMetric: useMetricUnits)
        : WorkoutFormatters.formatSplitPace(split.paceMinPerKm, useMetric: useMetricUnits);
    final isFullKm = (split.distanceKm - 1.0).abs() < 0.01;
    final imperialDistanceLabel =
        '${WorkoutFormatters.kmToMi(split.distanceKm).toStringAsFixed(2)} mi';

    // Compute pace bar ratio
    double barRatio = 0.0;
    final pace = WorkoutFormatters.splitOrderingPace(split, showSpeed: showSpeed);
    if (pace > 0 && maxPace > minPace) {
      barRatio = 1.0 - ((pace - minPace) / (maxPace - minPace)) * 0.7;
    } else if (pace > 0) {
      barRatio = 1.0;
    }
    barRatio = math.max(0.2, math.min(1.0, barRatio));

    final barColor = isFastest
        ? colors.primary
        : colors.primary.withValues(alpha: 0.45);

    return Row(
      children: [
        // Lap Badge — preserves 1.0 km split basis even in imperial display
        Container(
          width: useMetricUnits ? 52 : 62,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: isFastest
                ? colors.primaryTint
                : colors.surface2,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          ),
          child: useMetricUnits
              ? Text(
                  isFullKm
                      ? 'KM ${split.index}'
                      : '${split.distanceKm.toStringAsFixed(2)} KM',
                  style: KineticTypography.unitLabel.copyWith(
                    color: isFastest ? colors.primary : colors.textMuted,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '#${split.index}',
                      style: KineticTypography.caption.copyWith(
                        color: isFastest ? colors.primary : colors.textSecondary,
                        fontWeight: FontWeight.w800,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      imperialDistanceLabel,
                      style: KineticTypography.caption.copyWith(
                        color: isFastest ? colors.primary : colors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
        ),
        const SizedBox(width: 10),

        // Pace Bar
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  Container(
                    height: 6,
                    width: constraints.maxWidth,
                    decoration: BoxDecoration(
                      color: colors.primaryTint,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Container(
                    height: 6,
                    width: constraints.maxWidth * barRatio,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(width: 12),

        // Split Time
        Text(
          WorkoutFormatters.formatDurationFromSeconds(split.durationSeconds),
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textMuted,
          ),
        ),
        const SizedBox(width: 10),

        // Split Pace
        SizedBox(
          width: 62,
          child: Text(
            formattedRate,
            textAlign: TextAlign.right,
            style: KineticTypography.bodySmall.copyWith(
              color: isFastest ? colors.primary : colors.textPrimary,
              fontWeight: isFastest ? FontWeight.w800 : FontWeight.w600,
              fontFeatures: KineticTypography.tabularFigures,
            ),
          ),
        ),
      ],
    );
  }
}
