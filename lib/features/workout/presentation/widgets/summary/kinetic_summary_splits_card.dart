import 'dart:math' as math;
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticSummarySplitsCard extends StatelessWidget {
  final List<WorkoutLapSplit> lapSplits;
  final bool useMetricUnits;
  final AppLanguage currentLang;
  final bool showSpeed;

  const KineticSummarySplitsCard({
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

    // Find the fastest split (lowest pace min/km)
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
                  BladeIcon(
                    BladeIconName.chart,
                    size: 15,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    currentLang == AppLanguage.vi ? 'Phân tách cự ly' : 'Splits breakdown',
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textPrimary,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
              Text(
                WorkoutFormatters.formatSplitCount(lapSplits.length, currentLang),
                style: KineticTypography.bodySmall.copyWith(
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Splits List
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: lapSplits.length,
            separatorBuilder: (_, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 9),
                Container(height: 1, color: colors.borderSubtle),
                const SizedBox(height: 9),
              ],
            ),
            itemBuilder: (context, i) {
              final split = lapSplits[i];
              final isFastest = split.index == fastestIndex;
              final pace = WorkoutFormatters.splitOrderingPace(split, showSpeed: showSpeed);
              final double paceRatio = pace <= 0
                  ? 0.0
                  : maxPace > minPace
                  ? 1.0 - ((pace - minPace) / (maxPace - minPace)).clamp(0.0, 0.7)
                  : 1.0;

              final formattedRate = showSpeed
                  ? WorkoutFormatters.formatSplitSpeed(split, useMetric: useMetricUnits)
                  : WorkoutFormatters.formatSplitPace(split.paceMinPerKm, useMetric: useMetricUnits);
              final splitDuration = WorkoutFormatters.formatDurationFromSeconds(
                split.durationSeconds,
              );
              final isFullKm = (split.distanceKm - 1.0).abs() < 0.01;
              final imperialDistanceLabel =
                  '${WorkoutFormatters.kmToMi(split.distanceKm).toStringAsFixed(2)} mi';

              return Row(
                children: [
                  // Split Index — preserves 1.0 km split basis in imperial display
                  SizedBox(
                    width: useMetricUnits ? 48 : 60,
                    child: useMetricUnits
                        ? Text(
                            isFullKm
                                ? 'Km ${split.index}'
                                : '${split.distanceKm.toStringAsFixed(2)} km',
                            style: KineticTypography.bodySmall.copyWith(
                              color: isFastest
                                  ? colors.primary
                                  : colors.textSecondary,
                              fontWeight: isFastest
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${currentLang == AppLanguage.vi ? 'Chặng' : 'Split'} ${split.index}',
                                style: KineticTypography.caption.copyWith(
                                  color: isFastest
                                      ? colors.primary
                                      : colors.textSecondary,
                                  fontWeight: isFastest
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                              Text(
                                imperialDistanceLabel,
                                style: KineticTypography.caption.copyWith(
                                  color: colors.textMuted,
                                ),
                              ),
                            ],
                          ),
                  ),

                  // Pace progress bar
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Stack(
                        children: [
                          Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.primaryTint,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: math.max(0.2, paceRatio),
                            child: Container(
                              height: 6,
                              decoration: BoxDecoration(
                                color: isFastest
                                    ? colors.primary
                                    : colors.primary.withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Fastest badge if applicable
                  if (isFastest) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
                      ),
                      child: Text(
                        currentLang == AppLanguage.vi ? 'Nhanh nhất' : 'Fastest',
                        style: KineticTypography.unitLabel.copyWith(
                          color: colors.primary,
                        ),
                      ),
                    ),
                  ],

                  // Pace value & duration
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formattedRate,
                        style: KineticTypography.bodySmall.copyWith(
                          color: isFastest ? colors.primary : colors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontFeatures: KineticTypography.tabularFigures,
                        ),
                      ),
                      Text(
                        splitDuration,
                        style: KineticTypography.caption.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
