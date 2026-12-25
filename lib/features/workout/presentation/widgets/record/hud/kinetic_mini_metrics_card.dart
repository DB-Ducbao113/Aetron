import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_mini_hero_distance.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_mini_metric_column.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class _MiniPaceFields {
  const _MiniPaceFields({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;
}

class KineticMiniMetricsCard extends StatelessWidget {
  const KineticMiniMetricsCard({
    super.key,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.speedKmh,
    required this.avgSpeedKmh,
    required this.calories,
    this.caloriesLessThanOne = false,
    required this.activityType,
    required this.useMetricUnits,
    required this.isVi,
    required this.statusText,
    required this.gpsLabel,
    required this.gpsColor,
    this.onExpand,
    this.distanceSource = 'gps',
    this.compact = false,
  });

  final double distanceMeters;
  final int durationSeconds;
  final double speedKmh;
  final double avgSpeedKmh;
  final int? calories;
  final bool caloriesLessThanOne;
  final String activityType;
  final bool useMetricUnits;
  final bool isVi;
  final VoidCallback? onExpand;
  final String statusText;
  final String gpsLabel;
  final Color gpsColor;
  final String distanceSource;
  final bool compact;

  _MiniPaceFields _resolvePaceFields() {
    final safeSpeed = safeNonNegativeFinite(speedKmh);
    if (ActivityVisualSpec.isCyclingType(activityType)) {
      final speed = useMetricUnits
          ? safeSpeed
          : safeNonNegativeFinite(WorkoutFormatters.kmhToMph(safeSpeed));
      return _MiniPaceFields(
        label: isVi ? 'Tốc độ' : 'Speed',
        value: speed.toStringAsFixed(1),
        unit: WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits),
      );
    }
    return _MiniPaceFields(
      label: isVi ? 'Nhịp độ' : 'Pace',
      value: WorkoutFormatters.formatPaceFromSpeedKmh(
        safeSpeed,
        useMetric: useMetricUnits,
      ),
      unit: '',
    );
  }

  Widget _buildGrabCue(KineticColors colors) => ExcludeSemantics(
    child: Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.textMutedOnGlass.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        ),
        child: const SizedBox(width: 34, height: 4),
      ),
    ),
  );

  Widget _buildHeroDistance(
    FormattedLiveDistance distance, {
    required double fontSize,
  }) => KineticMiniHeroDistance(
    distance: distance,
    fontSize: fontSize,
    compact: compact,
    isVi: isVi,
  );

  Widget _buildStatRow(
    KineticColors colors,
    _MiniPaceFields pace, {
    required bool isNarrow,
  }) {
    final fullTime = isVi ? 'Thời gian' : 'Time';
    final fullCalories = isVi ? 'Calo' : 'Calories';
    final safeCalories = calories == null
        ? null
        : safeNonNegativeInt(calories!);
    final elapsed = WorkoutFormatters.formatElapsedClock(
      safeNonNegativeInt(durationSeconds),
    );
    return Row(
      children: [
        Expanded(
          child: KineticMiniMetricColumn(
            label: isNarrow && isVi ? 'T.gian' : fullTime,
            value: elapsed,
            unit: '',
            valueColor: colors.textPrimary,
            compact: compact,
          ),
        ),
        const KineticHairline(axis: Axis.vertical, length: 24, thickness: 0.5),
        Expanded(
          child: KineticMiniMetricColumn(
            label: pace.label,
            value: pace.value,
            unit: pace.unit,
            valueColor: colors.textPrimary,
            compact: compact,
          ),
        ),
        const KineticHairline(axis: Axis.vertical, length: 24, thickness: 0.5),
        Expanded(
          child: KineticMiniMetricColumn(
            label: isNarrow ? 'Cal' : fullCalories,
            value: formatLiveCalories(
              safeCalories,
              lessThanOne: caloriesLessThanOne,
            ),
            unit: safeCalories == null ? '' : 'kcal',
            valueColor: colors.textPrimary,
            compact: compact,
          ),
        ),
      ],
    );
  }

  Widget _buildCardBody(
    KineticColors colors,
    FormattedLiveDistance distance,
    Widget statRow,
  ) {
    final children = compact
        ? <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  flex: 4,
                  child: _buildHeroDistance(distance, fontSize: 34),
                ),
                const SizedBox(width: 8),
                Expanded(flex: 6, child: statRow),
              ],
            ),
          ]
        : _buildStandardChildren(colors, distance, statRow);
    return Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 8 : 10, 16, 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildGrabCue(colors),
          SizedBox(height: compact ? 6 : 8),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _buildStandardChildren(
    KineticColors colors,
    FormattedLiveDistance distance,
    Widget statRow,
  ) => <Widget>[
    Row(
      children: [
        Expanded(
          child: Text(
            statusText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.label.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
        ),
        if (onExpand != null)
          RotatedBox(
            quarterTurns: 3,
            child: BladeIcon(
              BladeIconName.chevR,
              size: 14,
              color: colors.textMutedOnGlass,
            ),
          ),
      ],
    ),
    const SizedBox(height: 6),
    _buildHeroDistance(distance, fontSize: 54),
    const SizedBox(height: 10),
    const KineticHairline(thickness: 0.5),
    const SizedBox(height: 10),
    statRow,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final distance = formatLiveDistance(
      distanceMeters: distanceMeters,
      useMetricUnits: useMetricUnits,
      distanceSource: distanceSource,
      isVi: isVi,
    );
    final pace = _resolvePaceFields();
    final expandHint = isVi
        ? 'Chạm để mở rộng số liệu lớn'
        : 'Tap to view large metrics';

    return LayoutBuilder(
      builder: (context, constraints) {
        final statRow = _buildStatRow(
          colors,
          pace,
          isNarrow: constraints.maxWidth < 360,
        );
        return Semantics(
          button: onExpand != null,
          hint: onExpand != null ? expandHint : null,
          onTap: onExpand,
          child: KineticPressable(
            onTap: onExpand,
            haptic: onExpand != null,
            pressedOpacity: 0.88,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(KineticTokens.radiusHero),
            ),
            child: _buildCardBody(colors, distance, statRow),
          ),
        );
      },
    );
  }
}
