import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_hairline.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_inset_row.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class KineticProfileActionTile extends StatelessWidget {
  const KineticProfileActionTile({
    super.key,
    this.icon,
    required this.label,
    this.subtitle,
    this.badgeText,
    this.iconColor,
    required this.onTap,
    this.isDestructive = false,
    this.bladeIcon,
    this.showDivider = true,
    this.showChevron,
  });

  final IconData? icon;
  final String label;
  final String? subtitle;
  final String? badgeText;
  final Color? iconColor;
  final VoidCallback onTap;
  final bool isDestructive;
  final BladeIconName? bladeIcon;
  final bool showDivider;
  final bool? showChevron;

  Widget? _buildLegacyLeading(KineticColors colors, Color accent, bool isIOS) {
    if (bladeIcon != null || icon == null) {
      return null;
    }
    return Container(
      width: 30,
      height: 30,
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: colors.isDark ? 0.18 : 0.12),
        shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
      ),
      child: Center(
        child: buildNativeMappedIcon(
          isIOS: isIOS,
          icon: icon!,
          size: 16,
          color: accent,
          strokeWidth: 1.7,
        ),
      ),
    );
  }

  Widget? _buildTrailing(
    KineticColors colors, {
    required bool showTrailingChevron,
  }) {
    final badge = badgeText;
    if (badge == null || badge.isEmpty) {
      return null;
    }
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 124),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colors.surface2,
                borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
              ),
              child: Text(
                badge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                  fontFeatures: KineticTypography.tabularFigures,
                ),
              ),
            ),
          ),
          if (showTrailingChevron) ...[
            const SizedBox(width: 6),
            BladeIcon(BladeIconName.chevR, size: 16, color: colors.textMuted),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final effectiveShowChevron = showChevron ?? !isDestructive;
    final accent = isDestructive
        ? colors.dangerText
        : (iconColor ?? colors.primary);
    final semanticParts = [
      label,
      if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
      if (badgeText != null && badgeText!.isNotEmpty) badgeText!,
    ].join(', ');

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        KineticInsetRow(
          title: label,
          subtitle: subtitle,
          leadingIcon: bladeIcon,
          leading: _buildLegacyLeading(colors, accent, isIOS),
          iconColor: accent,
          trailing: _buildTrailing(
            colors,
            showTrailingChevron: effectiveShowChevron,
          ),
          showChevron: effectiveShowChevron,
          isDestructive: isDestructive,
          semanticLabel: semanticParts,
          onTap: onTap,
        ),
        if (showDivider) const KineticHairline(indent: 58, thickness: 0.5),
      ],
    );
  }
}
