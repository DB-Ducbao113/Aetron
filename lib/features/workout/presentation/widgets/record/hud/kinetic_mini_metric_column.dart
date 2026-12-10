import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticMiniMetricColumn extends StatelessWidget {
  const KineticMiniMetricColumn({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    required this.valueColor,
    this.compact = false,
  });

  final String label;
  final String value;
  final String unit;
  final Color valueColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final semanticValue = unit.isEmpty ? value : '$value $unit';

    return Semantics(
      container: true,
      label: label,
      value: semanticValue,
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
              fontSize: compact ? 11.0 : 11.5,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  style: KineticTypography.tabular(
                    KineticTypography.metricSmall.copyWith(
                      fontSize: compact ? 17.5 : 20.0,
                      color: valueColor,
                      letterSpacing: -0.3,
                    ),
                    platform: platform,
                  ),
                ),
                if (unit.isNotEmpty) ...[
                  const SizedBox(width: 2),
                  Text(
                    unit,
                    style: KineticTypography.caption.copyWith(
                      fontSize: 11.0,
                      fontWeight: FontWeight.w700,
                      color: colors.textSecondary,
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
