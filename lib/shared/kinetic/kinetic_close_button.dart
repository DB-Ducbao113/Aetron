import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticCloseButton extends StatelessWidget {
  const KineticCloseButton({
    super.key,
    required this.onPressed,
    this.semanticsLabel,
    this.visualSize = 36.0,
    this.hitSize = KineticTokens.minTouchTarget,
    this.blurBackdrop = false,
  });

  final VoidCallback? onPressed;
  final String? semanticsLabel;
  final double visualSize;
  final double hitSize;
  final bool blurBackdrop;

  BoxDecoration _resolveDecoration(
    KineticColors colors, {
    required bool highContrast,
    required bool reduceTransparency,
  }) {
    if (highContrast || reduceTransparency) {
      return BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surface2,
        border: Border.all(
          color: colors.borderControl,
          width: highContrast ? 1.5 : 1.0,
        ),
      );
    }
    final isDark = colors.isDark;
    return BoxDecoration(
      shape: BoxShape.circle,
      color: isDark ? const Color(0x663A3A40) : const Color(0x70FFFFFF),
      border: Border.all(
        color: isDark ? const Color(0x3DFFFFFF) : const Color(0x473C3C43),
        width: 1.0,
      ),
    );
  }

  List<BoxShadow>? _resolveShadows(
    KineticColors colors, {
    required bool highContrast,
    required bool reduceTransparency,
  }) {
    if (highContrast || reduceTransparency) {
      return null;
    }
    return [
      BoxShadow(
        color: colors.isDark
            ? const Color(0x33000000)
            : const Color(0x140F172A),
        blurRadius: 8.0,
        offset: const Offset(0.0, 2.0),
        blurStyle: BlurStyle.outer,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final effectiveHit = math.max(hitSize, KineticTokens.minTouchTarget);
    final effectiveVisual = math.min(visualSize, effectiveHit);
    final resolvedLabel =
        semanticsLabel ??
        Localizations.of<MaterialLocalizations>(
          context,
          MaterialLocalizations,
        )?.closeButtonLabel ??
        'Close';
    final useBlur = blurBackdrop && KineticGlassSurface.canRenderGlass(context);
    final orb = DecoratedBox(
      decoration: _resolveDecoration(
        colors,
        highContrast: highContrast,
        reduceTransparency: reduceTransparency,
      ),
      child: Center(
        child: BladeIcon(
          BladeIconName.x,
          size: 16.0,
          color: colors.textPrimary,
          strokeWidth: 2.3,
        ),
      ),
    );
    final clipped = useBlur
        ? ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurDroplet,
                sigmaY: KineticTokens.blurDroplet,
              ),
              child: orb,
            ),
          )
        : orb;
    final shadows = _resolveShadows(
      colors,
      highContrast: highContrast,
      reduceTransparency: reduceTransparency,
    );
    final visual = SizedBox.square(
      dimension: effectiveVisual,
      child: shadows == null
          ? clipped
          : DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: shadows,
              ),
              child: clipped,
            ),
    );
    final button = SizedBox.square(
      dimension: effectiveHit,
      child: KineticPressable(
        onTap: onPressed,
        haptic: true,
        pressedOpacity: 0.76,
        pressedScale: 0.94,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(child: visual),
      ),
    );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: resolvedLabel,
      excludeSemantics: true,
      onTap: onPressed,
      child: onPressed == null ? Opacity(opacity: 0.45, child: button) : button,
    );
  }
}
