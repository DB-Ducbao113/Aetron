import 'package:fitness_exercise_application/features/workout/presentation/widgets/share/share_card_themes.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

const double _focusHaloGap = 2.0;

class ShareThemeSelector extends StatelessWidget {
  const ShareThemeSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    required this.isVi,
    this.enabled = true,
  });

  final ShareCardTheme selected;
  final ValueChanged<ShareCardTheme> onChanged;
  final bool isVi;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final selectorLabel = isVi ? 'Giao diện thẻ thành tích' : 'Poster theme';
    final content = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final theme in ShareCardTheme.values)
          _ShareThemePill(
            theme: theme,
            isSelected: theme == selected,
            isVi: isVi,
            onTap: enabled ? () => onChanged(theme) : null,
          ),
      ],
    );

    if (!enabled) {
      return Semantics(
        container: true,
        label: selectorLabel,
        value: shareCardThemeLabel(selected, isVi: isVi),
        enabled: false,
        excludeSemantics: true,
        child: ExcludeFocus(
          excluding: true,
          child: Opacity(
            opacity: 0.55,
            child: AbsorbPointer(absorbing: true, child: content),
          ),
        ),
      );
    }

    return Semantics(container: true, label: selectorLabel, child: content);
  }
}

class _ShareThemePill extends StatelessWidget {
  const _ShareThemePill({
    required this.theme,
    required this.isSelected,
    required this.isVi,
    required this.onTap,
  });

  final ShareCardTheme theme;
  final bool isSelected;
  final bool isVi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final palette = resolveShareCardPalette(theme);
    final label = shareCardThemeLabel(theme, isVi: isVi);
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final duration = reduceMotion ? Duration.zero : KineticTokens.motionTab;
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final bgColor = isSelected
        ? colors.glassInnerTint(
            context,
            colors.primary,
            opaqueFallback: colors.primaryTint,
          )
        : colors.glassInnerSurface(context, subtle: true);
    final borderColor = _resolveBorderColor(
      context,
      colors,
      isSelected: isSelected,
      highContrast: highContrast,
    );
    final borderWidth = isSelected || highContrast ? 1.5 : 0.5;
    final innerMinHeight = KineticTokens.minTouchTarget - _focusHaloGap * 2;

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: true,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.all(_focusHaloGap),
        pressedOpacity: 0.78,
        pressedScale: 0.97,
        borderRadius: radius,
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          constraints: BoxConstraints(minHeight: innerMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: radius,
            border: Border.all(color: borderColor, width: borderWidth),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.swatchColor,
                  border: Border.all(
                    color: colors.borderControlOnSurface2,
                    width: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 6),
                BladeIcon(
                  BladeIconName.check,
                  size: 13,
                  color: colors.textPrimary,
                  strokeWidth: 2.2,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Color _resolveBorderColor(
  BuildContext context,
  KineticColors colors, {
  required bool isSelected,
  required bool highContrast,
}) {
  if (highContrast) {
    return isSelected ? colors.primary : colors.borderControl;
  }
  return isSelected ? colors.primary : colors.glassInnerBorder(context);
}
