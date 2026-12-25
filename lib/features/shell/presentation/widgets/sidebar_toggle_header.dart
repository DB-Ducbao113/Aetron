import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';

class SidebarToggleHeader extends StatelessWidget {
  const SidebarToggleHeader({
    super.key,
    required this.expanded,
    required this.lang,
    required this.expandFactor,
    required this.innerRadius,
    required this.onToggle,
  });

  final bool expanded;
  final AppLanguage lang;
  final double expandFactor;
  final double innerRadius;
  final VoidCallback onToggle;

  String _toggleLabel() {
    final isVi = lang == AppLanguage.vi;
    if (expanded) {
      return isVi ? 'Thu gọn thanh điều hướng' : 'Collapse navigation';
    }
    return isVi ? 'Mở rộng thanh điều hướng' : 'Expand navigation';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final toggleLabel = _toggleLabel();
    final brandOpacity = ((expandFactor - 0.25) / 0.75).clamp(0.0, 1.0);

    return SizedBox(
      height: KineticTokens.minTouchTarget,
      child: Row(
        children: [
          const SizedBox(width: 4.0),
          Semantics(
            container: true,
            button: true,
            toggled: expanded,
            label: toggleLabel,
            child: KineticPressable(
              onTap: onToggle,
              pressedOpacity: 0.64,
              pressedScale: 1.06,
              borderRadius: BorderRadius.circular(innerRadius),
              child: SizedBox.square(
                dimension: KineticTokens.minTouchTarget,
                child: Center(
                  child: BladeIcon(
                    expanded ? BladeIconName.chevL : BladeIconName.chevR,
                    size: 18.0,
                    color: colors.textSecondary,
                    strokeWidth: 1.9,
                  ),
                ),
              ),
            ),
          ),
          if (expandFactor > 0.25)
            Expanded(
              child: ClipRect(
                child: Opacity(
                  opacity: brandOpacity,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6.0, right: 8.0),
                    child: Text(
                      'AETRON',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: KineticTypography.tabEyebrow.copyWith(
                        color: colors.textPrimary,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
