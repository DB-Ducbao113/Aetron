import 'package:fitness_exercise_application/features/analytics/presentation/widgets/analytics_a11y_utils.dart';
import 'package:fitness_exercise_application/features/analytics/presentation/widgets/trophy_display_formatter.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class TrophySportFilterStrip extends StatelessWidget {
  const TrophySportFilterStrip({
    super.key,
    required this.selectedSport,
    required this.isVi,
    required this.onChanged,
  });

  final String selectedSport;
  final bool isVi;
  final ValueChanged<String> onChanged;

  Color _resolveBg(KineticColors colors, bool isSelected, bool highContrast) {
    if (isSelected) {
      return highContrast
          ? colors.primaryTint
          : colors.primary.withValues(alpha: colors.isDark ? 0.22 : 0.13);
    }
    if (highContrast) {
      return colors.surface1;
    }
    return colors.isDark ? const Color(0x24787880) : const Color(0x12787880);
  }

  Color _resolveBorder(
    KineticColors colors,
    bool isSelected,
    bool highContrast,
  ) {
    if (isSelected) {
      return highContrast
          ? colors.primary
          : colors.primary.withValues(alpha: colors.isDark ? 0.42 : 0.28);
    }
    return highContrast ? colors.borderControl : colors.borderSubtle;
  }

  Color _resolveFg(KineticColors colors, bool isSelected, bool highContrast) {
    if (isSelected) {
      return colors.primary;
    }
    return highContrast ? colors.textPrimary : colors.textSecondary;
  }

  Widget _buildPill({
    required KineticColors colors,
    required bool highContrast,
    required String label,
    required bool isSelected,
    required Duration duration,
    required VoidCallback onTap,
  }) {
    final bg = _resolveBg(colors, isSelected, highContrast);
    final fg = _resolveFg(colors, isSelected, highContrast);
    final borderWidth = highContrast ? 1.5 : (isSelected ? 0.75 : 0.5);
    final border = Border.all(
      color: _resolveBorder(colors, isSelected, highContrast),
      width: borderWidth,
    );
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(
              minWidth: KineticTokens.minTouchTarget,
              minHeight: KineticTokens.minTouchTarget,
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              border: border,
            ),
            child: Text(
              label,
              maxLines: 1,
              style: KineticTypography.caption.copyWith(
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = analyticsHighContrastOf(context, colors);
    final duration = analyticsMotionDuration(context, KineticTokens.motionTab);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < trophySportFilterKeys.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _buildPill(
              colors: colors,
              highContrast: highContrast,
              label: formatTrophySportLabel(trophySportFilterKeys[i], isVi),
              isSelected: selectedSport == trophySportFilterKeys[i],
              duration: duration,
              onTap: () => onChanged(trophySportFilterKeys[i]),
            ),
          ],
        ],
      ),
    );
  }
}
