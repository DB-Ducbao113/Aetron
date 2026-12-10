import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

Color _defaultHairlineColor(BuildContext context, KineticColors colors) {
  if (colors.highContrast || NativeLiquidGlass.increaseContrastOf(context)) {
    return colors.borderSubtle;
  }
  return colors.isDark ? const Color(0x26FFFFFF) : const Color(0x1F3C3C43);
}

class KineticHairline extends StatelessWidget {
  const KineticHairline({
    super.key,
    this.axis = Axis.horizontal,
    this.thickness = 0.5,
    this.indent = 0.0,
    this.endIndent = 0.0,
    this.color,
    this.length,
  });

  final Axis axis;
  final double thickness;
  final double indent;
  final double endIndent;
  final Color? color;
  final double? length;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? _defaultHairlineColor(context, context.kinetic);
    final isHorizontal = axis == Axis.horizontal;
    final padding = isHorizontal
        ? EdgeInsetsDirectional.only(start: indent, end: endIndent)
        : EdgeInsets.only(top: indent, bottom: endIndent);
    return ExcludeSemantics(
      child: Padding(
        padding: padding,
        child: SizedBox(
          width: isHorizontal ? (length ?? double.infinity) : thickness,
          height: isHorizontal ? thickness : length,
          child: ColoredBox(color: resolved),
        ),
      ),
    );
  }
}

class KineticLabeledHairline extends StatelessWidget {
  const KineticLabeledHairline({
    super.key,
    required this.label,
    this.spacing = 12.0,
    this.thickness = 0.5,
    this.color,
    this.textStyle,
  });

  final String label;
  final double spacing;
  final double thickness;
  final Color? color;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final resolvedStyle =
        textStyle ??
        KineticTypography.bodySmall.copyWith(
          color: colors.textMuted,
          fontWeight: FontWeight.w600,
        );
    final line = KineticHairline(thickness: thickness, color: color);
    final text = Padding(
      padding: EdgeInsets.symmetric(horizontal: spacing),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: resolvedStyle,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelChild = constraints.hasBoundedWidth
            ? ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.75,
                ),
                child: text,
              )
            : text;
        return Row(
          children: [
            Expanded(child: line),
            labelChild,
            Expanded(child: line),
          ],
        );
      },
    );
  }
}
