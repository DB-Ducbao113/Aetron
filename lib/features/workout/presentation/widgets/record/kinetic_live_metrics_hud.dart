import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticLiveMetricsHud extends StatelessWidget {
  final double distanceMeters;
  final int durationSeconds;
  final int movingTimeSeconds;
  final double speedKmh;
  final double avgSpeedKmh;
  final int? calories;
  final int stepCount;
  final int cadenceSpm;
  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final bool isLargeMetricsMode;

  const KineticLiveMetricsHud({
    super.key,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.movingTimeSeconds,
    required this.speedKmh,
    required this.avgSpeedKmh,
    required this.calories,
    required this.stepCount,
    this.cadenceSpm = 0,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    this.isLargeMetricsMode = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isCycling = activityType.toLowerCase() == 'cycling';
    final distanceKm = distanceMeters / 1000.0;
    final displayDistance = useMetricUnits
        ? distanceKm
        : WorkoutFormatters.kmToMi(distanceKm);
    final distanceUnit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    ).toUpperCase();

    // Speed / Pace calculations
    final String primarySecondaryValue;
    final String primarySecondaryUnit;
    final String primarySecondaryLabel;
    final String? comparisonNote;
    final bool isSpeedFaster;

    if (isCycling) {
      primarySecondaryLabel = isVi ? 'Tốc độ tức thì' : 'Current Speed';
      final effectiveSpeed = useMetricUnits
          ? speedKmh
          : WorkoutFormatters.kmhToMph(speedKmh);
      primarySecondaryValue = effectiveSpeed.toStringAsFixed(1);
      primarySecondaryUnit = useMetricUnits ? 'km/h' : 'mph';

      final effectiveAvgSpeed = useMetricUnits
          ? avgSpeedKmh
          : WorkoutFormatters.kmhToMph(avgSpeedKmh);
      final diff = effectiveSpeed - effectiveAvgSpeed;
      isSpeedFaster = diff >= 0;
      final diffText =
          '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} ${useMetricUnits ? 'km/h' : 'mph'}';
      comparisonNote = '$diffText ${isVi ? 'so với trung bình' : 'vs avg'}';
    } else {
      primarySecondaryLabel = isVi ? 'Nhịp độ tức thì' : 'Live Pace';
      primarySecondaryValue = WorkoutFormatters.formatPaceFromSpeedKmh(
        speedKmh,
        useMetric: useMetricUnits,
      );
      primarySecondaryUnit = '';
      isSpeedFaster = speedKmh >= avgSpeedKmh;
      final avgPaceStr = WorkoutFormatters.formatPaceFromSpeedKmh(
        avgSpeedKmh,
        useMetric: useMetricUnits,
      );
      comparisonNote = '${isVi ? 'Nhịp độ TB' : 'Avg'}: $avgPaceStr';
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Primary Giant Central Hero Metric: Distance
        Center(
          child: Semantics(
            container: true,
            label: isVi ? 'Quãng đường' : 'Distance',
            value: '${displayDistance.toStringAsFixed(2)} $distanceUnit',
            excludeSemantics: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    displayDistance.toStringAsFixed(2),
                    style: KineticTypography.metricMega.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    distanceUnit,
                    style: KineticTypography.metricUnit.copyWith(
                      color: colors.primary,
                      letterSpacing: 0.8,
                      fontSize: isLargeMetricsMode ? 20 : 17,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Hairline Divider
        Container(
          height: 0.5,
          color: colors.borderSubtle,
          margin: const EdgeInsets.symmetric(horizontal: 4),
        ),
        const SizedBox(height: 12),

        // 2. Secondary Row: Speed/Pace & Elapsed Workout Time
        _MetricPair(
          children: [
            // Left Metric: Speed or Pace
            _MetricTile(
              label: primarySecondaryLabel,
              icon: isCycling ? BladeIconName.bolt : BladeIconName.run,
              value: primarySecondaryValue,
              unit: primarySecondaryUnit,
              note: comparisonNote,
              isNotePositive: isSpeedFaster,
            ),

            // Right Metric: Elapsed Time
            _MetricTile(
              label: isVi ? 'Thời gian' : 'Time',
              icon: BladeIconName.clock,
              value: WorkoutFormatters.formatElapsedClock(durationSeconds),
              unit: '',
              note:
                  '${isVi ? 'Di chuyển' : 'Moving'}: ${WorkoutFormatters.formatElapsedClock(movingTimeSeconds)}',
              isNotePositive: null,
              showLeftDivider: true,
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 3. Tertiary Row: Calories & Average Speed
        _MetricPair(
          children: [
            // Left: Calories burned
            _MetricTile(
              label: isVi ? 'Calo' : 'Calories',
              icon: BladeIconName.flame,
              value: calories?.toString() ?? '—',
              unit: calories == null ? '' : 'kcal',
              note: null,
              isNotePositive: null,
            ),

            // Right: Average Speed
            _MetricTile(
              label: isVi ? 'Tốc độ TB' : 'Avg Speed',
              icon: BladeIconName.chart,
              value:
                  (useMetricUnits
                          ? avgSpeedKmh
                          : WorkoutFormatters.kmhToMph(avgSpeedKmh))
                      .toStringAsFixed(1),
              unit: useMetricUnits ? 'km/h' : 'mph',
              note: null,
              isNotePositive: null,
              showLeftDivider: true,
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricPair extends StatelessWidget {
  const _MetricPair({required this.children});
  final List<_MetricTile> children;

  @override
  Widget build(BuildContext context) {
    double width(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final result = painter.width;
      painter.dispose();
      return result;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final required = children
            .map((tile) {
              final label =
                  width(
                    tile.label,
                    KineticTypography.unitLabel.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ) +
                  14;
              final value =
                  width(
                    tile.value,
                    KineticTypography.metricCard.copyWith(letterSpacing: -0.5),
                  ) +
                  (tile.unit.isEmpty
                      ? 0
                      : 4 +
                            width(
                              tile.unit,
                              KineticTypography.unitLabel.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ));
              return (label > value ? label : value) +
                  (tile.showLeftDivider ? 17 : 4);
            })
            .reduce((a, b) => a > b ? a : b);
        if (required * 2 + 2 <= constraints.maxWidth) {
          return Row(
            children: [
              Expanded(child: children[0]),
              const SizedBox(width: 2),
              Expanded(child: children[1]),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final BladeIconName icon;
  final String value;
  final String unit;
  final String? note;
  final bool? isNotePositive;

  /// V4: when true, the tile carries a hairline divider on its left edge
  /// instead of living in its own box.
  final bool showLeftDivider;

  const _MetricTile({
    required this.label,
    required this.icon,
    required this.value,
    required this.unit,
    this.note,
    this.isNotePositive,
    this.showLeftDivider = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    return Semantics(
      container: true,
      label: label,
      value: ['$value $unit'.trim(), ?note].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(showLeftDivider ? 14 : 2, 6, 2, 6),
        decoration: BoxDecoration(
          border: showLeftDivider
              ? Border(
                  left: BorderSide(
                    color: colors.borderSubtle.withValues(alpha: 0.7),
                    width: 1,
                  ),
                )
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row with Icon
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: KineticTypography.unitLabel.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textSecondary,
                    letterSpacing: 0.6,
                  ),
                ),
                BladeIcon(icon, size: 14, color: colors.primary),
              ],
            ),
            const SizedBox(height: 4),

            // Big Value + Unit
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: KineticTypography.metricCard.copyWith(
                    color: colors.textPrimary,
                    letterSpacing: -0.5,
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: KineticTypography.unitLabel.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),

            // Footnote / delta comparison
            if (note != null) ...[
              const SizedBox(height: 2),
              Row(
                children: [
                  if (isNotePositive != null) ...[
                    Icon(
                      isNotePositive!
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 11,
                      color: isNotePositive! ? colors.primary : colors.tertiary,
                    ),
                    const SizedBox(width: 2),
                  ],
                  Expanded(
                    child: Text(
                      note!,
                      style: KineticTypography.unitLabel.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isNotePositive != null
                            ? (isNotePositive!
                                  ? colors.primary
                                  : colors.tertiary)
                            : colors.textSecondary.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// V5: metrics section of the record screen's single flat bottom panel
/// (the panel surface/radius/border live in RecordScreen). Layout follows
/// the V5 board grammar: label row (activity name + GPS chip), HERO
/// distance, then a 3-stat row (time / pace-or-speed / calories).
/// Tapping still expands to the large metrics view via [onExpand].
class KineticMiniMetricsCard extends StatelessWidget {
  final double distanceMeters;
  final int durationSeconds;
  final double speedKmh;
  final double avgSpeedKmh;
  final int? calories;
  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final VoidCallback? onExpand;

  /// Panel label row content, derived by RecordScreen from session state
  /// (same wording as the live top bar).
  final String statusText;
  final String gpsLabel;
  final Color gpsColor;

  const KineticMiniMetricsCard({
    super.key,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.speedKmh,
    required this.avgSpeedKmh,
    required this.calories,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    required this.statusText,
    required this.gpsLabel,
    required this.gpsColor,
    this.onExpand,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isCycling = activityType.toLowerCase() == 'cycling';
    final distanceKm = distanceMeters / 1000.0;
    final displayDistance = useMetricUnits
        ? distanceKm
        : WorkoutFormatters.kmToMi(distanceKm);
    final distanceUnit = WorkoutFormatters.distanceUnitLabel(
      useMetric: useMetricUnits,
    ).toUpperCase();

    final String paceOrSpeedValue;
    final String paceOrSpeedUnit;
    final String paceOrSpeedLabel;
    if (isCycling) {
      paceOrSpeedLabel = isVi ? 'Tốc độ' : 'Speed';
      final effectiveSpeed = useMetricUnits
          ? speedKmh
          : WorkoutFormatters.kmhToMph(speedKmh);
      paceOrSpeedValue = effectiveSpeed.toStringAsFixed(1);
      paceOrSpeedUnit = useMetricUnits ? 'km/h' : 'mph';
    } else {
      paceOrSpeedLabel = isVi ? 'Nhịp độ' : 'Pace';
      paceOrSpeedValue = WorkoutFormatters.formatPaceFromSpeedKmh(
        speedKmh,
        useMetric: useMetricUnits,
      );
      paceOrSpeedUnit = '';
    }

    final durationFormatted = WorkoutFormatters.formatElapsedClock(
      durationSeconds,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 360;
        final timeLabel = isNarrow
            ? (isVi ? 'Giờ' : 'Time')
            : (isVi ? 'Thời gian' : 'Time');
        final caloriesLabel = isNarrow
            ? (isVi ? 'Cal' : 'Cal')
            : (isVi ? 'Calo' : 'Calories');
        double textWidth(String text, TextStyle style) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width;
        }

        final valueStyle = KineticTypography.metricSmall.copyWith(
          letterSpacing: -0.3,
        );
        final unitStyle = KineticTypography.unitLabel.copyWith(
          fontWeight: FontWeight.w800,
        );
        final labelStyle = KineticTypography.caption.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          fontSize: 9.5,
        );
        final widths = [
          textWidth(durationFormatted, valueStyle),
          textWidth(paceOrSpeedValue, valueStyle) +
              (paceOrSpeedUnit.isEmpty
                  ? 0
                  : 2 + textWidth(paceOrSpeedUnit, unitStyle)),
          textWidth(calories?.toString() ?? '—', valueStyle) +
              2 +
              textWidth('kcal', unitStyle),
          textWidth(timeLabel, labelStyle),
          textWidth(paceOrSpeedLabel, labelStyle),
          textWidth(caloriesLabel, labelStyle),
        ];
        final needed = widths.reduce((a, b) => a > b ? a : b);
        final available = constraints.maxWidth - 32;
        final columns = needed * 3 + 14 <= available
            ? 3
            : (needed * 2 <= available ? 2 : 1);
        final stats = [
          _MiniMetricColumn(
            label: timeLabel,
            value: durationFormatted,
            unit: '',
            valueColor: colors.textPrimary,
          ),
          _MiniMetricColumn(
            label: paceOrSpeedLabel,
            value: paceOrSpeedValue,
            unit: paceOrSpeedUnit,
            valueColor: colors.textPrimary,
          ),
          _MiniMetricColumn(
            label: caloriesLabel,
            value: calories?.toString() ?? '—',
            unit: 'kcal',
            valueColor: colors.textPrimary,
          ),
        ];

        return Material(
          color: Colors.transparent,
          child: Tooltip(
            message: isVi
                ? 'Chạm để mở rộng số liệu lớn'
                : 'Tap to view large metrics',
            child: InkWell(
              onTap: () {
                HapticFeedback.selectionClick();
                onExpand?.call();
              },
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(KineticTokens.radiusHero),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Label row: activity name + GPS chip
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KineticTypography.unitLabel.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textSecondary,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surface2,
                            borderRadius: BorderRadius.circular(
                              KineticTokens.radiusPill,
                            ),
                            border: Border.all(color: colors.borderSubtle),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              BladeIcon(
                                BladeIconName.gps,
                                size: 11,
                                color: gpsColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                gpsLabel,
                                style: KineticTypography.caption.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: gpsColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // HERO distance (Concept A: crisp 56pt tabular hero)
                    Semantics(
                      container: true,
                      label: isVi ? 'Quãng đường' : 'Distance',
                      value:
                          '${displayDistance.toStringAsFixed(2)} $distanceUnit',
                      excludeSemantics: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              displayDistance.toStringAsFixed(2),
                              style: KineticTypography.metricMega.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              distanceUnit,
                              style: KineticTypography.metricUnit.copyWith(
                                color: colors.primary,
                                letterSpacing: 0.8,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(height: 0.5, color: colors.borderSubtle),
                    const SizedBox(height: 12),

                    // 3-stat row: time / pace-or-speed / calories
                    if (columns == 3)
                      Row(
                        children: [
                          Expanded(child: stats[0]),
                          _buildDivider(colors),
                          Expanded(child: stats[1]),
                          _buildDivider(colors),
                          Expanded(child: stats[2]),
                        ],
                      )
                    else
                      Wrap(
                        runSpacing: 12,
                        children: [
                          for (final stat in stats)
                            SizedBox(width: available / columns, child: stat),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDivider(KineticColors colors) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      color: colors.borderSubtle.withValues(alpha: 0.4),
    );
  }
}

class _MiniMetricColumn extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color valueColor;

  const _MiniMetricColumn({
    required this.label,
    required this.value,
    required this.unit,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;

    return Semantics(
      container: true,
      label: label,
      value: '$value $unit'.trim(),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.textSecondary.withValues(alpha: 0.85),
              letterSpacing: 0.4,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.metricSmall.copyWith(
                    color: valueColor,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 2),
                Text(
                  unit,
                  style: KineticTypography.unitLabel.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
