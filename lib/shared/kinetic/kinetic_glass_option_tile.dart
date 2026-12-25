import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticGlassOptionTile extends StatelessWidget {
  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Color? accentColor;
  final bool isSelected;
  final bool isDestructive;
  final bool showChevron;
  final VoidCallback? onTap;

  const KineticGlassOptionTile({
    super.key,
    this.icon,
    this.leading,
    required this.title,
    this.subtitle,
    this.accentColor,
    this.isSelected = false,
    this.isDestructive = false,
    this.showChevron = true,
    this.onTap,
  });

  Color _resolveBackground(
    BuildContext context,
    KineticColors colors,
    Color effectiveColor,
  ) {
    if (isSelected) {
      return colors.glassInnerTint(
        context,
        effectiveColor,
        opaqueFallback: effectiveColor.withValues(
          alpha: colors.isDark ? 0.24 : 0.14,
        ),
      );
    }
    return colors.glassInnerSurface(context, subtle: true);
  }

  Color _resolveRim(
    KineticColors colors,
    Color effectiveColor,
    bool highContrast,
  ) {
    if (isSelected) {
      return highContrast
          ? effectiveColor
          : effectiveColor.withValues(alpha: 0.65);
    }
    if (isDestructive) {
      return colors.dangerText.withValues(alpha: highContrast ? 1.0 : 0.40);
    }
    if (highContrast) {
      return colors.borderControl;
    }
    return colors.isDark
        ? Colors.white.withValues(alpha: 0.12)
        : colors.borderSubtle;
  }

  Widget? _buildLeading(Color effectiveColor, bool isIOS) {
    if (leading != null) {
      return leading;
    }
    if (icon == null) {
      return null;
    }
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: effectiveColor.withValues(alpha: 0.14),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.32),
          width: 1.0,
        ),
      ),
      child: Center(
        child: buildNativeMappedIcon(
          isIOS: isIOS,
          icon: icon!,
          size: 19,
          color: effectiveColor,
          strokeWidth: 1.8,
        ),
      ),
    );
  }

  Widget? _buildTrailing(KineticColors colors, Color effectiveColor) {
    if (isSelected) {
      return BladeIcon(BladeIconName.check, color: effectiveColor, size: 19);
    }
    if (showChevron) {
      return BladeIcon(BladeIconName.chevR, color: colors.textMuted, size: 18);
    }
    return null;
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final effectiveColor = isDestructive
        ? colors.dangerText
        : (accentColor ?? colors.primary);
    final tileRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusPartialSheet,
      KineticTokens.spaceMD,
    );
    final shape = KineticTokens.squircleBorder(
      tileRadius,
      side: BorderSide(
        color: _resolveRim(colors, effectiveColor, highContrast),
        width: isSelected || highContrast ? 1.5 : 1.0,
      ),
    );
    final semanticText = subtitle == null ? title : '$title, $subtitle';
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final leadingWidget = _buildLeading(effectiveColor, isIOS);
    final trailingWidget = _buildTrailing(colors, effectiveColor);

    return Semantics(
      button: onTap != null,
      selected: isSelected,
      enabled: onTap != null,
      label: semanticText,
      excludeSemantics: true,
      onTap: onTap == null ? null : _handleTap,
      child: KineticPressable(
        onTap: onTap == null ? null : _handleTap,
        pressedOpacity: 0.72,
        minHeight: 48,
        borderRadius: BorderRadius.circular(tileRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: ShapeDecoration(
            color: _resolveBackground(context, colors, effectiveColor),
            shape: shape,
          ),
          child: Row(
            children: [
              if (leadingWidget != null) ...[
                leadingWidget,
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: KineticTypography.bodyMedium.copyWith(
                        color: isDestructive
                            ? colors.dangerText
                            : colors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: KineticTypography.bodySmall.copyWith(
                          color: GlassSurfaceScope.isInsideGlass(context)
                              ? colors.textMutedOnGlass
                              : colors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingWidget != null) ...[
                const SizedBox(width: 8),
                trailingWidget,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
