import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class KineticGlasslineScaffoldBody extends StatelessWidget {
  final Widget child;
  final bool showBottomScrim;
  final bool topSafeArea;

  const KineticGlasslineScaffoldBody({
    super.key,
    required this.child,
    this.showBottomScrim = true,
    this.topSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: KineticGlasslineBackdrop(isDark: colors.isDark),
            ),
          ),
        ),
        SafeArea(
          top: topSafeArea,
          bottom: false,
          left: true,
          right: true,
          maintainBottomViewPadding: false,
          child: child,
        ),
        if (showBottomScrim)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: KineticBottomDiffusionScrim(),
          ),
      ],
    );
  }
}

class KineticGlasslineBackdrop extends StatelessWidget {
  final bool isDark;

  const KineticGlasslineBackdrop({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final flatBackdrop =
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    if (flatBackdrop) {
      return ColoredBox(
        color: colors.background,
        child: const SizedBox.expand(),
      );
    }
    return CustomPaint(
      painter: _GlasslineBackdropPainter(
        isDark: isDark,
        backgroundColor: colors.background,
        accentGlowColor: colors.primary,
        secondaryGlowColor: colors.secondary,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class KineticBottomDiffusionScrim extends StatelessWidget {
  const KineticBottomDiffusionScrim({super.key});

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    if (screenWidth >= KineticTokens.sidebarBreakpoint) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final opaqueMode =
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    final maxAlpha = opaqueMode ? 0.92 : (colors.isDark ? 0.22 : 0.14);
    final midAlpha = opaqueMode ? 0.62 : maxAlpha * 0.45;
    final height = KineticTokens.bottomFootprintOf(context) + 14.0;
    return IgnorePointer(
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                colors.background.withValues(alpha: midAlpha),
                colors.background.withValues(alpha: maxAlpha),
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlasslineBackdropPainter extends CustomPainter {
  final bool isDark;
  final Color backgroundColor;
  final Color accentGlowColor;
  final Color secondaryGlowColor;

  const _GlasslineBackdropPainter({
    required this.isDark,
    required this.backgroundColor,
    required this.accentGlowColor,
    required this.secondaryGlowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (isDark) {
      _paintDark(canvas, size, rect);
      return;
    }
    _paintLight(canvas, size, rect);
  }

  void _paintDark(Canvas canvas, Size size, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: const Alignment(-0.2, -1.0),
          end: const Alignment(0.2, 1.0),
          colors: [
            Color.lerp(backgroundColor, secondaryGlowColor, 0.08)!,
            backgroundColor,
            Color.lerp(backgroundColor, Colors.black, 0.12)!,
          ],
          stops: const [0.0, 0.63, 1.0],
        ).createShader(rect),
    );
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * 1.05, size.height * 0.03),
      rx: size.width * 0.91,
      ry: size.height * 0.29,
      color: secondaryGlowColor.withValues(alpha: 0.18),
    );
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * -0.22, size.height * 0.62),
      rx: size.width * 0.78,
      ry: size.height * 0.34,
      color: secondaryGlowColor.withValues(alpha: 0.13),
    );
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * 1.10, size.height * 1.06),
      rx: size.width * 0.82,
      ry: size.height * 0.36,
      color: accentGlowColor.withValues(alpha: 0.08),
    );
  }

  void _paintLight(Canvas canvas, Size size, Rect rect) {
    canvas.drawRect(rect, Paint()..color = backgroundColor);
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * 1.02, size.height * 0.04),
      rx: size.width * 0.92,
      ry: size.height * 0.28,
      color: const Color(0xFF007AFF).withValues(alpha: 0.095),
    );
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * -0.18, size.height * 0.62),
      rx: size.width * 0.88,
      ry: size.height * 0.34,
      color: const Color(0xFF5AC8FA).withValues(alpha: 0.090),
    );
    _drawEllipticalGlow(
      canvas,
      center: Offset(size.width * 1.08, size.height * 1.02),
      rx: size.width * 0.86,
      ry: size.height * 0.34,
      color: const Color(0xFF5856D6).withValues(alpha: 0.065),
    );
  }

  void _drawEllipticalGlow(
    Canvas canvas, {
    required Offset center,
    required double rx,
    required double ry,
    required Color color,
  }) {
    if (rx <= 0 || ry <= 0) {
      return;
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1.0, ry / rx);
    final circleRect = Rect.fromCircle(center: Offset.zero, radius: rx);
    canvas.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..shader = RadialGradient(
          colors: [color, Colors.transparent],
          stops: const [0.0, 0.78],
        ).createShader(circleRect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GlasslineBackdropPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.accentGlowColor != accentGlowColor ||
      oldDelegate.secondaryGlowColor != secondaryGlowColor;
}
