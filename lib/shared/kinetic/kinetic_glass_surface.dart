import 'dart:ui' show ImageFilter;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/optical_edge_painter.dart';
import 'package:flutter/material.dart';

export 'native_accessibility_scope.dart' show GlassSurfaceScope;
export 'optical_edge_painter.dart' show OpticalEdgePainter;

bool _isApplePlatform(TargetPlatform platform) =>
    platform == TargetPlatform.iOS || platform == TargetPlatform.macOS;

class KineticGlassSurface extends StatelessWidget {
  const KineticGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = KineticTokens.radiusXL,
    this.sigma = KineticTokens.blurPill,
    this.padding,
    this.backgroundColor,
    this.borderColor,
    this.gradient,
    this.shadows,
    this.emphasis = false,
  });

  final Widget child;
  final double borderRadius;
  final double sigma;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final Gradient? gradient;
  final List<BoxShadow>? shadows;
  final bool emphasis;

  static bool canRenderGlass(BuildContext context) =>
      _isApplePlatform(Theme.of(context).platform) &&
      !context.kinetic.highContrast &&
      !NativeLiquidGlass.increaseContrastOf(context) &&
      !NativeLiquidGlass.reduceTransparencyOf(context) &&
      !GlassSurfaceScope.isInsideGlass(context);

  Widget _buildOpaqueFallback(
    KineticColors colors,
    BorderRadius radius,
    bool highContrast,
    bool forceOpaque,
    Widget content,
  ) {
    final fallbackSide = highContrast
        ? colors.borderControl
        : colors.borderSubtle;
    final sideColor = borderColor ?? fallbackSide;
    final resolvedGradient = forceOpaque ? null : gradient;
    final baseColor = backgroundColor ?? colors.surface1;
    final opaqueOrBase = forceOpaque
        ? Color.alphaBlend(baseColor, colors.surface1)
        : baseColor;
    final fillColor = resolvedGradient == null ? opaqueOrBase : null;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: fillColor,
        gradient: resolvedGradient,
        shape: RoundedSuperellipseBorder(
          borderRadius: radius,
          side: BorderSide(color: sideColor, width: highContrast ? 1.5 : 1.0),
        ),
        shadows: shadows,
      ),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final reduceTransparency = NativeLiquidGlass.reduceTransparencyOf(context);
    final radius = BorderRadius.circular(borderRadius);
    final content = padding == null
        ? child
        : Padding(padding: padding!, child: child);

    final isApple = _isApplePlatform(Theme.of(context).platform);
    if (!canRenderGlass(context)) {
      return _buildOpaqueFallback(
        colors,
        radius,
        highContrast,
        highContrast || reduceTransparency || !isApple,
        content,
      );
    }
    final hasTranslucentBg =
        backgroundColor != null && backgroundColor!.a < 0.999;
    final defaultGradient = colors.isDark ? _darkGradient : _lightGradient;
    final fillGradient =
        gradient ?? (hasTranslucentBg ? null : defaultGradient);
    final overrideSide = borderColor != null
        ? BorderSide(color: borderColor!, width: 0.75)
        : BorderSide.none;
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: radius),
        shadows: shadows,
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: fillGradient == null && hasTranslucentBg
                        ? backgroundColor
                        : null,
                    gradient: fillGradient,
                    shape: RoundedSuperellipseBorder(
                      borderRadius: radius,
                      side: overrideSide,
                    ),
                  ),
                ),
              ),
            ),
            CustomPaint(
              foregroundPainter: OpticalEdgePainter(
                radius: borderRadius,
                dark: colors.isDark,
                emphasis: emphasis,
              ),
              child: NativeLiquidGlassScope(
                enabled: false,
                child: GlassSurfaceScope(insideGlass: true, child: content),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _darkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x453A3A40), Color(0x362C2C32)],
  );
  static const _lightGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x4FFFFFFF), Color(0x36FFFFFF), Color(0x40F2F6FC)],
    stops: [0.0, 0.55, 1.0],
  );
}
