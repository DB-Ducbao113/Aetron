import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

String formatWeeklyGoalTarget(double value, String unit) {
  if (unit != 'km' && unit != 'mi') return value.round().toString();
  return value.toStringAsFixed((value - value.round()).abs() >= 0.05 ? 1 : 0);
}

class WeeklyGoalHeroMetric extends StatelessWidget {
  final String subtitle;
  final double current;
  final double target;
  final String unit;
  final bool unavailable;
  final bool isVi;

  const WeeklyGoalHeroMetric({
    super.key,
    required this.subtitle,
    required this.current,
    required this.target,
    required this.unit,
    required this.unavailable,
    required this.isVi,
  });

  String _semanticLabel(String targetText, bool isDistance) {
    if (unavailable) {
      return isVi
          ? '$subtitle: chưa có dữ liệu, mục tiêu $targetText $unit'
          : '$subtitle: unavailable, target $targetText $unit';
    }
    final currentText = isDistance
        ? current.toStringAsFixed(1)
        : current.round().toString();
    return isVi
        ? '$subtitle: $currentText trên $targetText $unit'
        : '$subtitle: $currentText of $targetText $unit';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final isDistance = unit == 'km' || unit == 'mi';
    final targetText = formatWeeklyGoalTarget(target, unit);

    return Semantics(
      container: true,
      label: _semanticLabel(targetText, isDistance),
      child: ExcludeSemantics(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 4,
          runSpacing: 4,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: KineticCountUp(
                value: current,
                formatter: unavailable ? (_) => '—' : null,
                decimals: isDistance ? 1 : 0,
                style: KineticTypography.displayLarge.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 33,
                  letterSpacing: -1.2,
                  height: 1.05,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '/ $targetText $unit',
                style: KineticTypography.tabular(
                  KineticTypography.headlineMedium.copyWith(
                    color: colors.textSecondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  platform: platform,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WeeklyGoalProgressBar extends StatelessWidget {
  final String label;
  final double progress;
  final int percent;
  final bool unavailable;
  final bool isVi;

  const WeeklyGoalProgressBar({
    super.key,
    required this.label,
    required this.progress,
    required this.percent,
    required this.unavailable,
    required this.isVi,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final unavailableText = isVi ? 'Chưa có dữ liệu' : 'Unavailable';
    final semanticValue = unavailable ? unavailableText : '$percent%';

    return Semantics(
      label: label,
      value: semanticValue,
      child: KineticProgressTrack(
        progress: progress,
        height: 7.0,
        fillGradient: LinearGradient(
          colors: [colors.accentFill, colors.secondary],
        ),
      ),
    );
  }
}
