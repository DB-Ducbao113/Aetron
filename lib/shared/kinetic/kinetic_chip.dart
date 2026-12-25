import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_surface_finish.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/material.dart';

class KineticChip extends StatefulWidget {
  final String label;
  final IconData? icon;
  final bool isSelected;
  final VoidCallback? onTap;
  final String? semanticLabel;

  const KineticChip({
    super.key,
    required this.label,
    this.icon,
    required this.isSelected,
    this.onTap,
    this.semanticLabel,
  });

  @override
  State<KineticChip> createState() => _KineticChipState();
}

class _KineticChipState extends State<KineticChip> {
  bool _pressed = false;

  Color _resolveBackground(
    BuildContext context,
    KineticColors colors,
    bool isIOS,
    bool highContrast,
  ) {
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    if (!widget.isSelected) {
      if (highContrast) {
        return colors.surface1;
      }
      if (insideGlass) {
        return colors.glassInnerSurface(context, subtle: true);
      }
      return colors.isDark ? const Color(0x24787880) : const Color(0x12787880);
    }
    if (highContrast) {
      return colors.primaryTint;
    }
    return colors.primary.withValues(alpha: colors.isDark ? 0.22 : 0.13);
  }

  Color _resolveBorderColor(
    KineticColors colors,
    bool isInteractive,
    bool highContrast,
  ) {
    if (highContrast) {
      return widget.isSelected ? colors.primary : colors.borderControl;
    }
    if (widget.isSelected) {
      return colors.primary.withValues(alpha: colors.isDark ? 0.42 : 0.28);
    }
    return isInteractive ? colors.borderSubtle : Colors.transparent;
  }

  Color _resolveTextColor(KineticColors colors, bool isIOS) {
    if (!widget.isSelected) {
      return colors.textSecondary;
    }
    return colors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final onTap = widget.onTap;
    final isInteractive = onTap != null;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast = NativeLiquidGlass.increaseContrastOf(context);
    final bg = _resolveBackground(context, colors, isIOS, highContrast);
    final borderColor = _resolveBorderColor(
      colors,
      isInteractive,
      highContrast,
    );
    final textColor = _resolveTextColor(colors, isIOS);
    final showBorder = highContrast || borderColor != Colors.transparent;
    final borderWidth = highContrast ? 1.5 : 0.75;

    final pill = AnimatedContainer(
      duration: KineticTokens.respectingReduceMotion(
        context,
        KineticTokens.motionTab,
      ),
      curve: KineticTokens.animCurve,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: showBorder
            ? Border.all(color: borderColor, width: borderWidth)
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon != null) ...[
            buildNativeMappedIcon(
              isIOS: isIOS,
              icon: widget.icon!,
              size: 15,
              color: textColor,
              strokeWidth: 1.8,
            ),
            const SizedBox(width: 6),
          ],
          Text(
            widget.label,
            style: KineticTypography.label.copyWith(
              color: textColor,
              fontWeight: widget.isSelected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );

    final visual = isInteractive
        ? KineticSurfaceFinish(
            radius: KineticTokens.radiusPill,
            pressed: _pressed,
            emphasis: widget.isSelected,
            contentSurface: true,
            scaleOnPress: true,
            child: pill,
          )
        : pill;

    final centered = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: KineticTokens.minTouchTarget,
      ),
      child: Center(widthFactor: 1.0, child: visual),
    );

    final body = isInteractive
        ? KineticPressable(
            onTap: onTap,
            haptic: true,
            onHighlightChanged: isIOS
                ? (value) => setState(() => _pressed = value)
                : null,
            pressedOpacity: 0.80,
            borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
            child: centered,
          )
        : centered;

    return Semantics(
      selected: widget.isSelected,
      button: isInteractive,
      enabled: isInteractive,
      label: widget.semanticLabel ?? widget.label,
      excludeSemantics: true,
      onTap: onTap,
      child: body,
    );
  }
}
