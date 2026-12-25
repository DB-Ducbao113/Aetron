import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class WorkoutClearMapHudButton extends StatelessWidget {
  const WorkoutClearMapHudButton({
    super.key,
    this.buttonKey,
    required this.tooltip,
    required this.sfSymbol,
    required this.icon,
    required this.foregroundColor,
    required this.onPressed,
    this.isHighlighted = false,
    this.forceDark = false,
  });

  final Key? buttonKey;
  final String tooltip;
  final String sfSymbol;
  final Widget icon;
  final Color foregroundColor;
  final VoidCallback onPressed;
  final bool isHighlighted;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final effectiveColors = (forceDark && !colors.isDark)
        ? (colors.highContrast
              ? KineticColors.darkHighContrast
              : KineticColors.dark)
        : colors;
    if (NativeLiquidGlass.enabledOf(context) &&
        !GlassSurfaceScope.isInsideGlass(context)) {
      return SizedBox.square(
        key: buttonKey,
        dimension: KineticTokens.minTouchTarget,
        child: NativeGlassControl(
          properties: {
            'kind': 'button',
            'surfaceStyle': forceDark ? 'clear' : 'regular',
            'label': tooltip,
            'symbol': sfSymbol,
            'iconSize': 17.0,
            'visualSize': 38.0,
            'active': isHighlighted,
            'accent': effectiveColors.primary.toARGB32(),
            'foreground': foregroundColor.toARGB32(),
            'dark': forceDark || colors.isDark,
            'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
          },
          onTap: (_) => onPressed(),
        ),
      );
    }
    final fallback = KeyedSubtree(
      key: buttonKey,
      child: KineticGlassIconButton(
        label: tooltip,
        icon: icon,
        active: isHighlighted,
        size: KineticTokens.minTouchTarget,
        visualSize: 38,
        onPressed: onPressed,
      ),
    );
    if (!forceDark || colors.isDark) {
      return fallback;
    }
    final theme = Theme.of(context);
    final dark = colors.highContrast
        ? KineticColors.darkHighContrast
        : KineticColors.dark;
    return Theme(
      data: theme.copyWith(
        brightness: Brightness.dark,
        extensions: {...theme.extensions, KineticColors: dark}.values,
      ),
      child: fallback,
    );
  }
}
