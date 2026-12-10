import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class ProfileBiometricTile extends StatelessWidget {
  const ProfileBiometricTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.badgeLabel,
    this.badgeColor,
  });

  final BladeIconName icon;
  final String label;
  final String value;
  final String? badgeLabel;
  final Color? badgeColor;

  Widget _buildBadge(KineticColors colors, String text, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: colors.isDark ? 0.22 : 0.14),
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              style: KineticTypography.caption.copyWith(
                color: colors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final semanticValue = badgeLabel == null ? value : '$value, $badgeLabel';
    final valueStyle = KineticTypography.bodyMedium.copyWith(
      color: colors.textPrimary,
      fontSize: 15,
      fontWeight: FontWeight.w700,
      fontFeatures: KineticTypography.tabularFigures,
    );

    return Semantics(
      container: true,
      label: '$label: $semanticValue',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceSM,
          vertical: 10,
        ),
        decoration: ShapeDecoration(
          color: colors.surface2,
          shape: KineticTokens.squircleBorder(
            KineticTokens.radiusMD,
            side: BorderSide(
              color: highContrast ? colors.borderControl : colors.borderSubtle,
              width: highContrast ? 1.2 : 0.5,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                BladeIcon(icon, size: 13, color: colors.textMuted),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: KineticTypography.unitLabel.copyWith(
                      color: colors.textMuted,
                      fontSize: 11,
                      letterSpacing: 0.4,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  value,
                  style: valueStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (badgeLabel != null)
                  _buildBadge(
                    colors,
                    badgeLabel!,
                    badgeColor ?? colors.primary,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
