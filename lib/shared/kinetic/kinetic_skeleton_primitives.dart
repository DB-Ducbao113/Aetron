import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_shimmer_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

Color _baseTone(KineticColors c, Color? override) =>
    override ?? (c.isDark ? c.surface2 : c.surface3);

Color _sweepTone(KineticColors c) =>
    c.isDark ? c.surface3 : c.surface1.withValues(alpha: 0.78);

Widget _withMargin(Widget child, EdgeInsetsGeometry? margin) =>
    margin == null ? child : Padding(padding: margin, child: child);

Widget _shimmerPaint(
  BuildContext context, {
  required Color base,
  required Color highlight,
  Size size = Size.zero,
  Widget? child,
}) => CustomPaint(
  painter: _ShimmerPainter(
    progress: KineticShimmerHost.progressOf(context),
    baseColor: base,
    highlightColor: highlight,
  ),
  size: size,
  child: child,
);

class _ShimmerPainter extends CustomPainter {
  const _ShimmerPainter({
    required this.progress,
    required this.baseColor,
    required this.highlightColor,
  });

  final double? progress;
  final Color baseColor;
  final Color highlightColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final bounds = Offset.zero & size;
    if (baseColor.a > 0) {
      canvas.drawRect(bounds, Paint()..color = baseColor);
    }
    final active = progress;
    if (active == null) return;
    final width = size.width * 0.45;
    final dx = (size.width + width) * active - width;
    final rect = Rect.fromLTWH(dx, 0, width, size.height);
    final clearSweep = highlightColor.withValues(alpha: 0);
    final shader = LinearGradient(
      colors: [clearSweep, highlightColor, clearSweep],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(rect);
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(rect, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShimmerPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.highlightColor != highlightColor;
}

class KineticSkeletonBox extends StatelessWidget {
  const KineticSkeletonBox({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = KineticTokens.radiusSM,
    this.margin,
    this.color,
  });

  final double? width;
  final double? height;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.kinetic;
    var result = _shimmerPaint(
      context,
      base: _baseTone(c, color),
      highlight: _sweepTone(c),
      size: Size(width ?? double.infinity, height ?? 16),
    );
    if (borderRadius > 0) {
      result = ClipRSuperellipse(
        borderRadius: BorderRadius.circular(borderRadius),
        child: result,
      );
    }
    return _withMargin(result, margin);
  }
}

class KineticSkeletonCard extends StatelessWidget {
  const KineticSkeletonCard({
    super.key,
    this.child,
    this.width,
    this.height,
    this.padding = const EdgeInsets.all(KineticTokens.spaceMD),
    this.borderRadius = KineticTokens.radiusCard,
    this.margin,
    this.color,
    this.borderColor,
  });

  final Widget? child;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final c = context.kinetic;
    final base = color ?? c.surface1;
    final side = BorderSide(
      color: borderColor ?? c.borderSubtle,
      width: c.highContrast ? 1.5 : 1.0,
    );
    final shape = KineticTokens.squircleBorder(borderRadius, side: side);
    final shadows = c.isDark
        ? KineticTokens.shadowCardDark()
        : KineticTokens.shadowCardLight();
    final sweep = c.isDark ? c.surface2 : c.surface2.withValues(alpha: 0.72);
    final inner = child != null
        ? ColoredBox(
            color: base,
            child: Padding(padding: padding, child: child),
          )
        : _shimmerPaint(
            context,
            base: base,
            highlight: sweep,
            child: Padding(padding: padding, child: const SizedBox.expand()),
          );
    final card = SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: KineticTokens.squircleBorder(borderRadius),
          shadows: shadows,
        ),
        child: ClipRSuperellipse(
          borderRadius: BorderRadius.circular(borderRadius),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: ShapeDecoration(shape: shape),
            child: inner,
          ),
        ),
      ),
    );
    return _withMargin(card, margin);
  }
}

class KineticSkeletonCircle extends StatelessWidget {
  const KineticSkeletonCircle({
    super.key,
    this.size = 48,
    this.margin,
    this.color,
  });

  final double size;
  final EdgeInsetsGeometry? margin;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.kinetic;
    final circle = SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: c.borderSubtle,
              width: c.highContrast ? 1.5 : 1.0,
            ),
          ),
          child: _shimmerPaint(
            context,
            base: _baseTone(c, color),
            highlight: _sweepTone(c),
          ),
        ),
      ),
    );
    return _withMargin(circle, margin);
  }
}
