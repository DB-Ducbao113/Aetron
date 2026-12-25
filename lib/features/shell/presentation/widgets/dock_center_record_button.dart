import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_surface_style.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class DockCenterRecordButton extends StatelessWidget {
  const DockCenterRecordButton({
    super.key,
    required this.selected,
    required this.label,
    required this.positionHint,
    required this.orbSize,
    required this.iconSize,
    required this.fontSize,
    required this.labelBottomInset,
    required this.opaque,
    required this.useGlass,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final String positionHint;
  final double orbSize;
  final double iconSize;
  final double fontSize;
  final double labelBottomInset;
  final bool opaque;
  final bool useGlass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;
    final captionColor = selected ? colors.primary : colors.textMutedOnGlass;
    final glyphColor = selected ? Colors.white : colors.accentFill;
    final orbTopPadding = orbSize >= 32.0 ? 4.0 : 3.0;

    final orb = SizedBox.square(
      dimension: orbSize,
      child: DecoratedBox(
        decoration: dockDetachedOrbDecoration(
          colors,
          selected: selected,
          opaque: opaque,
          useGlass: useGlass,
        ),
        child: CustomPaint(
          foregroundPainter: opaque || !useGlass
              ? null
              : OpticalEdgePainter(
                  radius: orbSize / 2,
                  dark: colors.isDark,
                  emphasis: selected,
                ),
          child: Center(
            child: BladeIcon(
              BladeIconName.plus,
              color: glyphColor,
              size: iconSize,
              strokeWidth: 2.2,
            ),
          ),
        ),
      ),
    );

    final orbTarget = AnimatedContainer(
      duration: duration,
      constraints: const BoxConstraints.tightFor(
        width: KineticTokens.minTouchTarget,
        height: KineticTokens.minTouchTarget,
      ),
      alignment: Alignment.topCenter,
      padding: EdgeInsets.only(top: orbTopPadding),
      child: AnimatedScale(
        scale: selected ? 1.05 : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: orb,
      ),
    );

    final caption = MediaQuery.withClampedTextScaling(
      maxScaleFactor: kDockMaxTextScaleFactor,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ExcludeSemantics(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: KineticTypography.caption.copyWith(
              color: captionColor,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontSize: fontSize,
              letterSpacing: -0.15,
              height: 1.12,
            ),
          ),
        ),
      ),
    );

    final interactive = KineticPressable(
      onTap: onTap,
      haptic: true,
      pressedOpacity: 0.90,
      pressedScale: 0.96,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(top: 0.0, child: orbTarget),
          Positioned(
            left: 2.0,
            right: 2.0,
            bottom: labelBottomInset,
            child: Center(child: caption),
          ),
        ],
      ),
    );

    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: label,
      hint: positionHint,
      child: interactive,
    );
  }
}
