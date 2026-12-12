import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class KineticMiniHeroDistance extends StatelessWidget {
  const KineticMiniHeroDistance({
    super.key,
    required this.distance,
    required this.fontSize,
    required this.compact,
    required this.isVi,
  });

  final FormattedLiveDistance distance;
  final double fontSize;
  final bool compact;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    return Semantics(
      container: true,
      label: isVi ? 'Quãng đường' : 'Distance',
      value: distance.semanticValue,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              distance.valueText,
              style: KineticTypography.tabular(
                KineticTypography.metricMega.copyWith(
                  fontSize: fontSize,
                  color: colors.textPrimary,
                ),
                platform: platform,
              ),
            ),
            if (distance.unitText.isNotEmpty) ...[
              const SizedBox(width: 5),
              Text(
                distance.unitText,
                style: KineticTypography.metricUnit.copyWith(
                  color: colors.primary,
                  letterSpacing: 0.6,
                  fontSize: compact ? 14 : 16,
                ),
              ),
            ],
            if (distance.statusNote != null) ...[
              const SizedBox(width: 8),
              Text(
                distance.statusNote!,
                style: KineticTypography.label.copyWith(
                  fontSize: 12,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
