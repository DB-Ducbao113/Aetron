import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/workout_clear_map_hud_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class WorkoutFullMapZoomStack extends StatelessWidget {
  const WorkoutFullMapZoomStack({
    super.key,
    required this.currentLang,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onRecenter,
  });

  final AppLanguage currentLang;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onRecenter;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final iconColor = colors.textPrimary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WorkoutClearMapHudButton(
          buttonKey: const Key('full-map-zoom-in-btn'),
          tooltip: isVi ? 'Phóng to bản đồ' : 'Zoom in',
          sfSymbol: BladeIcon.sfSymbolFor(BladeIconName.plus),
          foregroundColor: iconColor,
          icon: BladeIcon(BladeIconName.plus, size: 18, color: iconColor),
          onPressed: onZoomIn,
        ),
        const SizedBox(height: 8),
        WorkoutClearMapHudButton(
          buttonKey: const Key('full-map-zoom-out-btn'),
          tooltip: isVi ? 'Thu nhỏ bản đồ' : 'Zoom out',
          sfSymbol: 'minus',
          foregroundColor: iconColor,
          icon: ExcludeSemantics(
            child: Container(
              width: 14,
              height: 1.9,
              decoration: BoxDecoration(
                color: iconColor,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
          onPressed: onZoomOut,
        ),
        const SizedBox(height: 8),
        WorkoutClearMapHudButton(
          buttonKey: const Key('full-map-recenter-btn'),
          tooltip: isVi ? 'Căn giữa toàn cung đường' : 'Fit full route',
          sfSymbol: BladeIcon.sfSymbolFor(BladeIconName.locate),
          foregroundColor: colors.primary,
          icon: BladeIcon(
            BladeIconName.locate,
            size: 18,
            color: colors.primary,
          ),
          onPressed: onRecenter,
        ),
      ],
    );
  }
}

Color _resolveHudPillFill(
  KineticColors colors, {
  required bool highContrast,
  required bool reduceTransparency,
}) {
  if (reduceTransparency) {
    return colors.surface1.withValues(alpha: 1.0);
  }
  if (highContrast) {
    return colors.surface1.withValues(alpha: 0.96);
  }
  return colors.surface1.withValues(alpha: colors.isDark ? 0.84 : 0.90);
}

class WorkoutFullMapLegend extends StatelessWidget {
  const WorkoutFullMapLegend({super.key, required this.currentLang});

  final AppLanguage currentLang;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final fillColor = _resolveHudPillFill(
      colors,
      highContrast: highContrast,
      reduceTransparency: reduceTransparency,
    );
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final textStyle = KineticTypography.caption.copyWith(
      color: colors.textPrimary,
      fontWeight: FontWeight.w600,
    );

    return IgnorePointer(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 230),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            border: Border.all(
              color: borderColor,
              width: highContrast ? 1.5 : 0.5,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Wrap(
              spacing: 10,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xFF15803D),
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(width: 8, height: 8),
                    ),
                    const SizedBox(width: 5),
                    Text(isVi ? 'Xuất phát' : 'Start', style: textStyle),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BladeIcon(
                      BladeIconName.flag,
                      size: 11,
                      color: colors.isDark
                          ? colors.primary
                          : const Color(0xFF0B57D0),
                    ),
                    const SizedBox(width: 4),
                    Text(isVi ? 'Kết thúc' : 'Finish', style: textStyle),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WorkoutFullMapExploreHint extends StatelessWidget {
  const WorkoutFullMapExploreHint({
    super.key,
    required this.visible,
    required this.currentLang,
  });

  final bool visible;
  final AppLanguage currentLang;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final fillColor = _resolveHudPillFill(
      colors,
      highContrast: highContrast,
      reduceTransparency: reduceTransparency,
    );
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: reduceMotion ? Duration.zero : KineticTokens.animNormal,
          curve: KineticTokens.animCurve,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: fillColor,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: Border.all(
                color: borderColor,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BladeIcon(
                    BladeIconName.route,
                    size: 15,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      isVi
                          ? 'Kéo để khám phá · Chụm để thu phóng'
                          : 'Drag to explore · Pinch to zoom',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.bodySmall.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
