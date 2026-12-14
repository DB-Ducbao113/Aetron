import 'package:fitness_exercise_application/features/profile/domain/entities/user_goal.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_intensity_model.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/goal/goal_target_bounds.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

class GoalIntensityBar extends StatefulWidget {
  const GoalIntensityBar({
    super.key,
    required this.goalType,
    required this.value,
    required this.minValue,
    required this.maxValue,
    required this.step,
    required this.unit,
    required this.intensity,
    required this.isVi,
    required this.onChanged,
  });

  final GoalType goalType;
  final double value;
  final double minValue;
  final double maxValue;
  final double step;
  final String unit;
  final GoalIntensityInfo intensity;
  final bool isVi;
  final ValueChanged<double> onChanged;

  @override
  State<GoalIntensityBar> createState() => _GoalIntensityBarState();
}

class _GoalIntensityBarState extends State<GoalIntensityBar> {
  double? _lastSnappedValue;

  @override
  void didUpdateWidget(covariant GoalIntensityBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final configChanged =
        oldWidget.goalType != widget.goalType ||
        oldWidget.minValue != widget.minValue ||
        oldWidget.maxValue != widget.maxValue ||
        oldWidget.step != widget.step;
    final lastSnapped = _lastSnappedValue;
    final externallyUpdated =
        lastSnapped != null &&
        (widget.value - oldWidget.value).abs() > 1e-9 &&
        (widget.value - lastSnapped).abs() > 1e-9;
    if (configChanged || externallyUpdated) {
      _lastSnappedValue = null;
    }
  }

  int? _resolveDivisions(double safeMin, double safeMax) {
    final span = safeMax - safeMin;
    if (!widget.step.isFinite || widget.step <= 0.0 || span <= 0.0) {
      return null;
    }
    final count = (span / widget.step).round();
    return count > 0 && count <= 16 ? count : null;
  }

  double _snapValue(double raw, double safeMin, double safeMax) {
    if (!widget.step.isFinite || widget.step <= 0.0 || raw >= safeMax) {
      return clampGoalValue(raw, safeMin, safeMax);
    }
    final steps = ((raw - safeMin) / widget.step).round();
    return clampGoalValue(safeMin + steps * widget.step, safeMin, safeMax);
  }

  void _handleSliderChanged(
    double next, {
    required double safeMin,
    required double safeMax,
    required double safeValue,
    required int? divisions,
  }) {
    final snapped = _snapValue(next, safeMin, safeMax);
    final previous = _lastSnappedValue ?? safeValue;
    final changed = (snapped - previous).abs() > 1e-9;
    _lastSnappedValue = snapped;
    if (divisions == null && changed) {
      HapticFeedback.selectionClick();
    }
    if (changed) {
      widget.onChanged(snapped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = isGoalHighContrast(context, colors);
    final label = widget.intensity.labelFor(isVi: widget.isVi);
    final safeMin = sanitizeGoalValue(widget.minValue, fallback: 0.0);
    final rawMax = sanitizeGoalValue(widget.maxValue, fallback: safeMin + 1.0);
    final safeMax = rawMax > safeMin ? rawMax : safeMin + 1.0;
    final safeValue = clampGoalValue(widget.value, safeMin, safeMax);
    final divisions = _resolveDivisions(safeMin, safeMax);
    final pillBorder = highContrast
        ? Border.all(color: colors.borderControl, width: 1.5)
        : null;
    final sliderLabel = widget.isVi
        ? 'Điều chỉnh mức mục tiêu'
        : 'Adjust target';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticSlider(
          value: safeValue,
          min: safeMin,
          max: safeMax,
          divisions: divisions,
          activeColor: widget.intensity.color,
          semanticsLabel: sliderLabel,
          semanticFormatter: (current) {
            final snapped = _snapValue(current, safeMin, safeMax);
            return '${formatGoalTargetValue(snapped, widget.goalType)} ${widget.unit}';
          },
          onChanged: (next) => _handleSliderChanged(
            next,
            safeMin: safeMin,
            safeMax: safeMax,
            safeValue: safeValue,
            divisions: divisions,
          ),
          onChangeEnd: (_) => _lastSnappedValue = null,
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: widget.intensity.color.withValues(
              alpha: colors.isDark ? 0.16 : 0.10,
            ),
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            border: pillBorder,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BladeIcon(
                widget.intensity.icon,
                size: 14,
                color: widget.intensity.color,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.caption.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: widget.intensity.color,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
