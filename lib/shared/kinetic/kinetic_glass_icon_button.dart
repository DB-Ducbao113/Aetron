import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_surface.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_pressable.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class KineticGlassIconButton extends StatefulWidget {
  const KineticGlassIconButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.size = KineticTokens.minTouchTarget,
    this.visualSize = KineticTokens.iconControlVisualSize,
    this.active = false,
    this.isToggle = false,
    this.blurBackdrop = true,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;
  final double size;
  final double? visualSize;
  final bool active;
  final bool isToggle;
  final bool blurBackdrop;

  @override
  State<KineticGlassIconButton> createState() => _KineticGlassIconButtonState();
}

class _KineticGlassIconButtonState extends State<KineticGlassIconButton> {
  bool _pressed = false;

  void _handleTap() {
    final callback = widget.onPressed;
    if (callback == null) {
      return;
    }
    HapticFeedback.selectionClick();
    callback();
  }

  Widget _resolveDisplayIcon(bool isIOS, KineticColors colors) {
    final icon = widget.icon;
    if (icon is BladeIcon && isIOS && icon.name == BladeIconName.gps) {
      final resolvedColor = icon.color ?? colors.textPrimary;
      final fallbackIcon = Icon(
        widget.active ? CupertinoIcons.location_fill : CupertinoIcons.location,
        size: icon.size,
        color: resolvedColor,
      );
      return NativeSfSymbol(
        symbol: sfSymbolFor(BladeIconName.gps, active: widget.active),
        size: icon.size,
        color: resolvedColor,
        strokeWidth: icon.strokeWidth,
        fallback: fallbackIcon,
      );
    }
    return icon;
  }

  Color _resolveOrbBorderColor(KineticColors colors) {
    if (widget.active) {
      return colors.primary;
    }
    return colors.isDark
        ? const Color(0x4DB6DCFF)
        : const Color.fromRGBO(60, 60, 67, 0.14);
  }

  LinearGradient _orbGlassGradient(bool isDark) {
    if (isDark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x13CAE9FF), Color(0x10314B6B), Color(0x171A4781)],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0x5CFFFFFF), Color(0x39FFFFFF), Color(0x1B4EABE7)],
    );
  }

  List<BoxShadow>? _resolveOrbShadow(
    KineticColors colors, {
    required bool highContrast,
    required bool opaqueFallback,
    required bool insideGlass,
  }) {
    if (highContrast || opaqueFallback || insideGlass) {
      return null;
    }
    final isDark = colors.isDark;
    return [
      BoxShadow(
        color: isDark ? const Color(0x40000000) : const Color(0x1F1F406E),
        blurRadius: isDark ? 13 : 12,
        offset: const Offset(0, 4),
      ),
    ];
  }

  BoxDecoration _buildOrbDecoration(
    KineticColors colors, {
    required bool highContrast,
    required bool opaqueFallback,
    required bool insideGlass,
  }) {
    if (highContrast || opaqueFallback) {
      final sideColor = widget.active ? colors.primary : colors.borderControl;
      return BoxDecoration(
        shape: BoxShape.circle,
        color: colors.surface1,
        border: Border.all(color: sideColor, width: highContrast ? 1.5 : 1.0),
      );
    }
    final isDark = colors.isDark;
    if (isDark && insideGlass) {
      final sideColor = widget.active
          ? colors.primary
          : Colors.white.withValues(alpha: 0.22);
      return BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.14),
        border: Border.all(color: sideColor, width: 0.75),
      );
    }
    return BoxDecoration(
      shape: BoxShape.circle,
      color: isDark ? const Color(0x1B314B6B) : const Color(0x44FFFFFF),
      gradient: _orbGlassGradient(isDark),
      border: Border.all(color: _resolveOrbBorderColor(colors), width: 1.0),
    );
  }

  Widget _buildNativeButton(
    BuildContext context,
    KineticColors colors,
    BladeIcon glyph,
    double hitSize,
    double orbSize,
  ) {
    final symbol = sfSymbolFor(glyph.name, active: widget.active);
    return SizedBox.square(
      dimension: hitSize,
      child: NativeGlassControl(
        properties: {
          'kind': 'button',
          'label': widget.label,
          'symbol': symbol,
          'iconSize': glyph.size > 17 ? 17.0 : glyph.size,
          'visualSize': orbSize,
          'active': widget.active,
          'enabled': widget.onPressed != null,
          'accent': colors.primary.toARGB32(),
          'foreground': (glyph.color ?? colors.textPrimary).toARGB32(),
          'dark': colors.isDark,
          'reduceMotion': NativeLiquidGlass.reduceMotionOf(context),
        },
        onTap: (_) => widget.onPressed?.call(),
      ),
    );
  }

  Duration _scaleDuration(bool isIOS, bool reduceMotion) {
    if (!isIOS || reduceMotion) {
      return Duration.zero;
    }
    return Duration(milliseconds: _pressed ? 90 : 210);
  }

  Widget _buildScaledOrb({
    required KineticColors colors,
    required double orbSize,
    required bool isIOS,
    required bool highContrast,
    required bool opaqueFallback,
    required bool insideGlass,
    required bool useBlur,
    required bool reduceMotion,
  }) {
    final orb = DecoratedBox(
      decoration: _buildOrbDecoration(
        colors,
        highContrast: highContrast,
        opaqueFallback: opaqueFallback,
        insideGlass: insideGlass,
      ),
      child: Center(child: _resolveDisplayIcon(isIOS, colors)),
    );
    final visual = useBlur
        ? ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: KineticTokens.blurPill,
                sigmaY: KineticTokens.blurPill,
              ),
              child: orb,
            ),
          )
        : orb;
    final shadows = _resolveOrbShadow(
      colors,
      highContrast: highContrast,
      opaqueFallback: opaqueFallback,
      insideGlass: insideGlass,
    );
    final shadowed = shadows == null
        ? visual
        : DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: shadows,
            ),
            child: visual,
          );
    final targetScale = isIOS && _pressed && !reduceMotion ? 1.06 : 1.0;
    return SizedBox.square(
      dimension: orbSize,
      child: AnimatedScale(
        scale: targetScale,
        duration: _scaleDuration(isIOS, reduceMotion),
        curve: _pressed ? Curves.easeOutCubic : Curves.easeOutBack,
        child: shadowed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hitSize = math.max(widget.size, KineticTokens.minTouchTarget);
    final preferredVisual =
        widget.visualSize ?? KineticTokens.iconControlVisualSize;
    final orbSize = math.min(preferredVisual, hitSize);
    final glyph = widget.icon;
    final insideGlass = GlassSurfaceScope.isInsideGlass(context);

    if (NativeLiquidGlass.enabledOf(context) &&
        !insideGlass &&
        glyph is BladeIcon) {
      return _buildNativeButton(context, colors, glyph, hitSize, orbSize);
    }

    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final useBlur =
        widget.blurBackdrop && KineticGlassSurface.canRenderGlass(context);
    final scaledOrb = _buildScaledOrb(
      colors: colors,
      orbSize: orbSize,
      isIOS: isIOS,
      highContrast: highContrast,
      opaqueFallback: !isIOS || reduceTransparency,
      insideGlass: insideGlass,
      useBlur: useBlur,
      reduceMotion: reduceMotion,
    );

    final isEnabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: isEnabled,
      toggled: (widget.isToggle || widget.active) ? widget.active : null,
      label: widget.label,
      excludeSemantics: true,
      onTap: isEnabled ? _handleTap : null,
      child: SizedBox.square(
        dimension: hitSize,
        child: KineticPressable(
          onTap: isEnabled ? _handleTap : null,
          onHighlightChanged: isIOS
              ? (value) => setState(() => _pressed = value)
              : null,
          pressedOpacity: 0.88,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: Center(child: scaledOrb),
        ),
      ),
    );
  }
}
