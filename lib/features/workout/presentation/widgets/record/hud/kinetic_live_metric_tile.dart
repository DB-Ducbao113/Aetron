import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

@immutable
class LivePaceSpeedDisplay {
  const LivePaceSpeedDisplay({
    required this.label,
    required this.value,
    required this.unit,
    required this.note,
    required this.isPositive,
  });

  final String label;
  final String value;
  final String unit;
  final String? note;
  final bool? isPositive;
}

bool? _resolveDeltaDirection(double safeSpeed, double safeAvg) {
  final valid =
      safeSpeed > 0.1 && safeAvg > 0.1 && (safeSpeed - safeAvg).abs() > 0.15;
  return valid ? safeSpeed > safeAvg : null;
}

double _convertSpeed(double speedKmh, {required bool useMetricUnits}) {
  if (useMetricUnits) {
    return speedKmh;
  }
  return safeNonNegativeFinite(WorkoutFormatters.kmhToMph(speedKmh));
}

LivePaceSpeedDisplay _buildCyclingDisplay({
  required double safeSpeed,
  required double safeAvg,
  required bool useMetricUnits,
  required bool isVi,
  required bool? direction,
}) {
  final unit = WorkoutFormatters.speedUnitLabel(useMetric: useMetricUnits);
  final current = _convertSpeed(safeSpeed, useMetricUnits: useMetricUnits);
  final average = _convertSpeed(safeAvg, useMetricUnits: useMetricUnits);
  final diff = current - average;
  final prefix = diff >= 0.0 ? '+' : '';
  final suffix = isVi ? 'so với trung bình' : 'vs avg';
  final hasSpeed = safeSpeed > 0.1 || safeAvg > 0.1;
  final note = hasSpeed
      ? '$prefix${diff.toStringAsFixed(1)} $unit $suffix'
      : null;
  return LivePaceSpeedDisplay(
    label: isVi ? 'Tốc độ tức thì' : 'Current Speed',
    value: current.toStringAsFixed(1),
    unit: unit,
    note: note,
    isPositive: direction,
  );
}

LivePaceSpeedDisplay _buildRunningPaceDisplay({
  required double safeSpeed,
  required double safeAvg,
  required bool useMetricUnits,
  required bool isVi,
  required bool? direction,
}) {
  final paceValue = WorkoutFormatters.formatPaceFromSpeedKmh(
    safeSpeed,
    useMetric: useMetricUnits,
  );
  final avgPaceStr = WorkoutFormatters.formatPaceFromSpeedKmh(
    safeAvg,
    useMetric: useMetricUnits,
  );
  final avgPrefix = isVi ? 'Nhịp độ TB' : 'Avg';
  return LivePaceSpeedDisplay(
    label: isVi ? 'Nhịp độ tức thì' : 'Live Pace',
    value: paceValue,
    unit: '',
    note: '$avgPrefix: $avgPaceStr',
    isPositive: direction,
  );
}

LivePaceSpeedDisplay buildLivePaceSpeedDisplay({
  required bool isCycling,
  required double speedKmh,
  required double avgSpeedKmh,
  required bool useMetricUnits,
  required bool isVi,
}) {
  final safeSpeed = safeNonNegativeFinite(speedKmh);
  final safeAvg = safeNonNegativeFinite(avgSpeedKmh);
  final direction = _resolveDeltaDirection(safeSpeed, safeAvg);
  if (isCycling) {
    return _buildCyclingDisplay(
      safeSpeed: safeSpeed,
      safeAvg: safeAvg,
      useMetricUnits: useMetricUnits,
      isVi: isVi,
      direction: direction,
    );
  }
  return _buildRunningPaceDisplay(
    safeSpeed: safeSpeed,
    safeAvg: safeAvg,
    useMetricUnits: useMetricUnits,
    isVi: isVi,
    direction: direction,
  );
}

class KineticLiveMetricTile extends StatelessWidget {
  const KineticLiveMetricTile({
    super.key,
    required this.label,
    required this.icon,
    required this.value,
    required this.unit,
    this.note,
    this.isNotePositive,
    this.showLeftDivider = false,
    this.isLarge = false,
  });

  final String label;
  final BladeIconName icon;
  final String value;
  final String unit;
  final String? note;
  final bool? isNotePositive;
  final bool showLeftDivider;
  final bool isLarge;

  Color _resolveNoteColor(KineticColors colors, bool highContrast) {
    final positive = isNotePositive;
    if (positive == null) {
      return colors.textSecondary;
    }
    return positive
        ? resolveRecordSuccessInk(colors, highContrast: highContrast)
        : resolveRecordWarningInk(colors, highContrast: highContrast);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final noteColor = _resolveNoteColor(colors, highContrast);
    final digitFontSize = isLarge ? 32.0 : 22.0;
    final dividerColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final dividerWidth = highContrast ? 1.2 : 0.5;
    final leftBorder = showLeftDivider
        ? Border(
            left: BorderSide(color: dividerColor, width: dividerWidth),
          )
        : null;
    final noteStyle = KineticTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: noteColor,
    );

    return Semantics(
      container: true,
      label: label,
      value: ['$value $unit'.trim(), ?note].join(', '),
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.fromLTRB(showLeftDivider ? 14 : 2, 8, 2, 8),
        decoration: BoxDecoration(border: leftBorder),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.label.copyWith(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                BladeIcon(icon, size: 14, color: colors.primary),
              ],
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value,
                    style: KineticTypography.tabular(
                      KineticTypography.metricCard.copyWith(
                        fontSize: digitFontSize,
                        color: colors.textPrimary,
                        letterSpacing: -0.5,
                        height: 1.08,
                      ),
                      platform: platform,
                    ),
                  ),
                  if (unit.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      unit,
                      style: KineticTypography.label.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (note != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  if (isNotePositive != null) ...[
                    RecordDirectionArrow(
                      upward: isNotePositive!,
                      size: 11,
                      color: noteColor,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Expanded(
                    child: buildTabularMixedText(
                      note!,
                      baseStyle: noteStyle,
                      platform: platform,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
