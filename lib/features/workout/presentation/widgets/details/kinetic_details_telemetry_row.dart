import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticDetailsTelemetryRow extends StatelessWidget {
  const KineticDetailsTelemetryRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.currentLang,
    this.isHighlighted = false,
    this.caption,
  });

  final BladeIconName icon;
  final String label;
  final String value;
  final AppLanguage currentLang;
  final bool isHighlighted;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final stacked = MediaQuery.textScalerOf(context).scale(1.0) >= 1.6;
    final isMissing = value == kMissingMetricSymbol;
    final iconColor = isHighlighted ? colors.primary : colors.textSecondary;
    final labelStyle = KineticTypography.label.copyWith(
      color: isHighlighted ? colors.textPrimary : colors.textSecondary,
      fontWeight: isHighlighted ? FontWeight.w600 : FontWeight.w500,
    );
    final valueStyle = KineticTypography.tabular(
      KineticTypography.label.copyWith(
        color: isHighlighted ? colors.primary : colors.textPrimary,
        fontWeight: FontWeight.w700,
      ),
      platform: platform,
    );
    final valueWidget = Semantics(
      label: isMissing
          ? '$label: ${missingMetricSemanticsLabel(currentLang)}'
          : '$label: $value',
      excludeSemantics: true,
      child: Text(
        value,
        textAlign: stacked ? TextAlign.start : TextAlign.end,
        style: valueStyle,
      ),
    );
    final note = caption;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (stacked) ...[
          Row(
            children: [
              BladeIcon(icon, size: 15, color: iconColor),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: labelStyle)),
            ],
          ),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(left: 23), child: valueWidget),
        ] else
          Row(
            children: [
              BladeIcon(icon, size: 15, color: iconColor),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: labelStyle)),
              const SizedBox(width: 10),
              Flexible(child: valueWidget),
            ],
          ),
        if (note != null && note.isNotEmpty) ...[
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Text(
              note,
              style: KineticTypography.caption.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
