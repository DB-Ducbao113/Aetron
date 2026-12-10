import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

enum KineticTextActionStyle { plain, tinted, glass }

class KineticTextAction extends StatelessWidget {
  const KineticTextAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.color,
    this.style = KineticTextActionStyle.plain,
    this.fontSize,
    this.fontWeight = FontWeight.w600,
    this.padding,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final BladeIconName? leadingIcon;
  final BladeIconName? trailingIcon;
  final Color? color;
  final KineticTextActionStyle style;
  final double? fontSize;
  final FontWeight fontWeight;
  final EdgeInsetsGeometry? padding;
  final String? semanticsLabel;

  EdgeInsetsGeometry _resolvePadding() {
    if (padding != null) {
      return padding!;
    }
    if (style == KineticTextActionStyle.plain) {
      return const EdgeInsets.symmetric(horizontal: 8.0, vertical: 10.0);
    }
    return const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0);
  }

  Widget _decorateGlassSurface(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
    bool reduceTransparency,
    BorderRadius pillRadius,
    Widget child,
  ) {
    final canBlur = KineticGlassSurface.canRenderGlass(context);
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);
    final glassFill = colors.isDark
        ? const Color(0x293A3A40)
        : const Color(0x53FFFFFF);
    final fallbackFill = !highContrast && !reduceTransparency && insideGlass
        ? colors.glassInnerSurface(context)
        : colors.surface1;
    final subtleBorder = colors.isDark
        ? const Color(0x26FFFFFF)
        : const Color(0x1F3C3C43);
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        color: canBlur ? glassFill : fallbackFill,
        borderRadius: pillRadius,
        border: Border.all(
          color: highContrast ? colors.borderControl : subtleBorder,
          width: highContrast ? 1.5 : 0.75,
        ),
      ),
      child: child,
    );
    if (!canBlur) {
      return pill;
    }
    return ClipRRect(
      borderRadius: pillRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: KineticTokens.blurDroplet,
          sigmaY: KineticTokens.blurDroplet,
        ),
        child: pill,
      ),
    );
  }

  Widget _decorateSurface(
    BuildContext context,
    KineticColors colors,
    Color foreground,
    Widget child,
  ) {
    if (style == KineticTextActionStyle.plain) {
      return child;
    }
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    if (style == KineticTextActionStyle.tinted) {
      final tint = foreground.withValues(alpha: colors.isDark ? 0.20 : 0.12);
      final background = reduceTransparency || highContrast
          ? Color.alphaBlend(tint, colors.surface1)
          : tint;
      return DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: pillRadius,
          border: highContrast
              ? Border.all(color: colors.borderControl, width: 1.5)
              : null,
        ),
        child: child,
      );
    }
    return _decorateGlassSurface(
      context,
      colors,
      highContrast,
      reduceTransparency,
      pillRadius,
      child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final enabled = onPressed != null;
    final foreground = color ?? colors.primary;
    final resolvedFontSize = fontSize ?? 15.0;
    final iconSize = resolvedFontSize + 1.0;
    final row = Padding(
      padding: _resolvePadding(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leadingIcon != null) ...[
            BladeIcon(leadingIcon!, size: iconSize, color: foreground),
            const SizedBox(width: 6.0),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.label.copyWith(
                color: foreground,
                fontSize: resolvedFontSize,
                fontWeight: fontWeight,
                letterSpacing: -0.1,
              ),
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: 6.0),
            BladeIcon(trailingIcon!, size: iconSize, color: foreground),
          ],
        ],
      ),
    );
    final pressedOpacity = switch (style) {
      KineticTextActionStyle.plain => 0.48,
      KineticTextActionStyle.tinted => 0.72,
      KineticTextActionStyle.glass => 0.78,
    };
    final pressedScale = style == KineticTextActionStyle.plain ? 1.0 : 0.97;
    final pressable = KineticPressable(
      onTap: onPressed,
      haptic: true,
      pressedOpacity: pressedOpacity,
      pressedScale: pressedScale,
      minWidth: KineticTokens.minTouchTarget,
      minHeight: KineticTokens.minTouchTarget,
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      child: Center(
        widthFactor: 1.0,
        child: _decorateSurface(context, colors, foreground, row),
      ),
    );
    final handler = onPressed;
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      onTap: handler == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              handler();
            },
      child: enabled ? pressable : Opacity(opacity: 0.42, child: pressable),
    );
  }
}
