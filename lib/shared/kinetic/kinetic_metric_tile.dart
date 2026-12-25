import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/material.dart';

class KineticMetricTile extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final IconData? icon;
  final Color? accentColor;
  final bool compact;

  final bool hero;
  final String? semanticLabel;

  const KineticMetricTile({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.icon,
    this.accentColor,
    this.compact = false,
    this.hero = false,
    this.semanticLabel,
  });

  TextStyle _resolveValueStyle(KineticColors colors) {
    final base = hero
        ? KineticTypography.metricMega
        : KineticTypography.metricHero;
    final resolved = !hero && compact ? KineticTypography.metricMedium : base;
    return resolved.copyWith(color: colors.textPrimary);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final accent = accentColor ?? colors.primary;

    return Semantics(
      label: semanticLabel ?? '$label: $value $unit',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                buildNativeMappedIcon(
                  isIOS: isIOS,
                  icon: icon!,
                  size: 14,
                  color: accent,
                  strokeWidth: 1.8,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textMuted,
                  fontSize: compact ? 11 : 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: _resolveValueStyle(colors)),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: KineticTypography.unitLabel.copyWith(
                    color: colors.textMuted,
                    fontSize: compact ? 11 : 12,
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
