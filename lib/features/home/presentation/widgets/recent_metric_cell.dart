import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class RecentMetricCell extends StatelessWidget {
  final String value;
  final String label;
  final String? semanticLabel;

  const RecentMetricCell({
    super.key,
    required this.value,
    required this.label,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final valueStyle = KineticTypography.tabular(
      KineticTypography.metricSmall.copyWith(
        color: colors.textPrimary,
        fontWeight: FontWeight.w800,
        fontSize: 18,
        letterSpacing: -0.5,
      ),
      platform: platform,
    );

    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        excluding: semanticLabel is String,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: valueStyle, maxLines: 1),
            ),
            if (label.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                label,
                style: KineticTypography.caption.copyWith(
                  color: colors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: textScale >= 1.5 ? 2 : 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
