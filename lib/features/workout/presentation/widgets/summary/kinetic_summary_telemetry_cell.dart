import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticTelemetryMetricCell extends StatelessWidget {
  const KineticTelemetryMetricCell({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.currentLang,
    this.unit,
    this.subtitle,
    this.semanticsLabel,
  });

  final String label;
  final String value;
  final BladeIconName icon;
  final AppLanguage currentLang;
  final String? unit;
  final String? subtitle;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isMissing = value == kMissingMetricSymbol;
    final displayUnit = isMissing ? null : unit;
    final hasUnit = displayUnit != null && displayUnit.isNotEmpty;
    final String semanticValue;
    if (isMissing) {
      semanticValue = '$label: ${missingMetricSemanticsLabel(currentLang)}';
    } else if (hasUnit) {
      semanticValue = '$label: $value $displayUnit';
    } else {
      semanticValue = '$label: $value';
    }
    final valueStyle = KineticTypography.tabular(
      KineticTypography.metricCard.copyWith(color: colors.textPrimary),
      platform: platform,
    );
    final unitStyle = KineticTypography.caption.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w600,
    );
    final subtitleText = subtitle;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 78),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KineticTypography.caption.copyWith(
                      color: colors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: BladeIcon(icon, size: 14, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: semanticsLabel ?? semanticValue,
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
                      value,
                      maxLines: 1,
                      softWrap: false,
                      style: valueStyle,
                    ),
                    if (hasUnit) ...[
                      const SizedBox(width: 4),
                      Text(displayUnit, style: unitStyle),
                    ],
                  ],
                ),
              ),
            ),
            if (subtitleText != null && subtitleText.isNotEmpty) ...[
              const SizedBox(height: 4),
              _buildSubtitle(subtitleText, colors, platform),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubtitle(
    String subtitleText,
    KineticColors colors,
    TargetPlatform platform,
  ) {
    final textWidget = buildTabularMixedText(
      subtitleText,
      baseStyle: KineticTypography.caption.copyWith(
        color: colors.textSecondary,
      ),
      platform: platform,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
    if (!subtitleText.contains(kMissingMetricSymbol)) {
      return textWidget;
    }
    final spoken = subtitleText.replaceAll(
      kMissingMetricSymbol,
      missingMetricSemanticsLabel(currentLang),
    );
    return Semantics(label: spoken, excludeSemantics: true, child: textWidget);
  }
}
