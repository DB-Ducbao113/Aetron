import 'package:fitness_exercise_application/features/shell/presentation/widgets/dock_tab_spec.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/analytics_navigation_icon.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class DockNavTabItem extends StatelessWidget {
  const DockNavTabItem({
    super.key,
    required this.bladeIcon,
    this.isAnalytics = false,
    required this.label,
    required this.positionHint,
    required this.selected,
    required this.fontSize,
    required this.iconSize,
    required this.labelBottomInset,
    required this.onTap,
  });

  final BladeIconName bladeIcon;
  final bool isAnalytics;
  final String label;
  final String positionHint;
  final bool selected;
  final double fontSize;
  final double iconSize;
  final double labelBottomInset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;
    final itemColor = selected ? colors.primary : colors.textMutedOnGlass;

    final tabContent = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(2.0, 2.0, 2.0, labelBottomInset),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: Center(
                child: AnimatedScale(
                  scale: isIOS && selected ? 1.05 : 1.0,
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: isAnalytics
                      ? AnalyticsNavigationIcon(
                          size: iconSize,
                          color: itemColor,
                          strokeWidth: selected ? 1.9 : 1.65,
                        )
                      : BladeIcon(
                          bladeIcon,
                          size: iconSize,
                          color: itemColor,
                          strokeWidth: selected ? 1.9 : 1.65,
                        ),
                ),
              ),
            ),
            const SizedBox(height: 1.5),
            MediaQuery.withClampedTextScaling(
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
                      color: itemColor,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: fontSize,
                      letterSpacing: -0.15,
                      height: 1.12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final interactive = KineticPressable(
      onTap: onTap,
      pressedOpacity: 0.72,
      pressedScale: 0.96,
      haptic: true,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: tabContent,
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
