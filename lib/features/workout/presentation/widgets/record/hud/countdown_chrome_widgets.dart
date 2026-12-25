import 'package:fitness_exercise_application/features/workout/presentation/utils/activity_visual_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/countdown_copy.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class CountdownActivityPill extends StatelessWidget {
  const CountdownActivityPill({
    super.key,
    required this.spec,
    required this.highContrast,
  });

  final ActivityVisualSpec spec;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final borderColor = highContrast
        ? colors.borderControl
        : spec.accentColor.withValues(alpha: 0.42);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: spec.surfaceTint,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          side: BorderSide(color: borderColor, width: highContrast ? 1.4 : 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            BladeIcon(spec.icon, color: spec.accentColor, size: 17),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.label.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CountdownFooterAction extends StatelessWidget {
  const CountdownFooterAction({
    super.key,
    required this.copy,
    required this.canSkip,
    required this.isLockingGps,
    required this.highContrast,
    required this.onSkip,
  });

  final CountdownCopySpec copy;
  final bool canSkip;
  final bool isLockingGps;
  final bool highContrast;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    if (canSkip && !isLockingGps) {
      return KineticButton(
        label: copy.skipLabel,
        semanticLabel: copy.skipSemanticLabel,
        variant: KineticButtonVariant.secondary,
        isFullWidth: false,
        preferNativeGlass: false,
        height: KineticTokens.minTouchTarget,
        onPressed: onSkip,
      );
    }
    final colors = context.kinetic;
    final effectiveHighContrast =
        highContrast ||
        colors.highContrast ||
        NativeLiquidGlass.increaseContrastOf(context);
    final opaque =
        effectiveHighContrast ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final Color fillColor;
    if (opaque) {
      fillColor = colors.surface2;
    } else if (insideGlass) {
      fillColor = colors.glassInnerSurface(context);
    } else {
      fillColor = colors.isDark
          ? const Color(0xFFFFFFFF).withValues(alpha: 0.12)
          : const Color(0xFF000000).withValues(alpha: 0.06);
    }
    final borderColor = effectiveHighContrast
        ? colors.borderControl
        : colors.glassInnerBorder(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fillColor,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          side: BorderSide(
            color: borderColor,
            width: effectiveHighContrast ? 1.2 : 0.5,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KineticLoadingIndicator(color: colors.primary, width: 18, height: 5),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                copy.preparingLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
