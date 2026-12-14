import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KeyTelemetryMetricCell extends StatelessWidget {
  const KeyTelemetryMetricCell({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.unavailableLabel,
    required this.icon,
    required this.accentColor,
    this.numericValue,
    this.decimalPlaces = 0,
    this.formatter,
  });

  final String label;
  final String value;
  final num? numericValue;
  final int decimalPlaces;
  final String Function(num current)? formatter;
  final String unit;
  final String unavailableLabel;
  final BladeIconName icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isMissing = value == '—' && numericValue == null;
    final spokenValue = isMissing
        ? unavailableLabel
        : (unit.isNotEmpty ? '$value $unit' : value);
    final valueStyle = KineticTypography.tabular(
      KineticTypography.metricCompact.copyWith(color: colors.textPrimary),
      platform: platform,
    );

    return Semantics(
      container: true,
      label: '$label: $spokenValue',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textSecondary,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceXXS),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accentColor.withValues(alpha: 0.12),
                ),
                child: Center(
                  child: BladeIcon(icon, size: 14, color: accentColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                if (numericValue != null)
                  KineticCountUp(
                    value: numericValue!,
                    decimalPlaces: decimalPlaces,
                    formatter: formatter,
                    style: valueStyle,
                  )
                else
                  Text(value, style: valueStyle),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: KineticTokens.spaceXXS),
                  Text(
                    unit,
                    style: KineticTypography.unitLabel.copyWith(
                      color: accentColor,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
