import 'package:fitness_exercise_application/shared/kinetic/kinetic_shimmer_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/widgets.dart';

/// Non-spinning horizontal shimmer pill used for compact inline busy states
/// (buttons, icon actions, status badges, and delete overlays).
class KineticLoadingIndicator extends StatelessWidget {
  const KineticLoadingIndicator({
    super.key,
    required this.color,
    this.width = 24.0,
    this.height = 6.0,
    this.borderRadius = KineticTokens.radiusPill,
    this.semanticLabel,
  });

  final Color color;
  final double width;
  final double height;
  final double borderRadius;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final pill = KineticShimmerHost(
      duration: const Duration(milliseconds: 1200),
      child: _ShimmerPillPaint(
        color: color,
        width: width,
        height: height,
        borderRadius: borderRadius,
      ),
    );
    if (semanticLabel == null) {
      return pill;
    }
    return Semantics(
      label: semanticLabel,
      liveRegion: true,
      excludeSemantics: true,
      child: pill,
    );
  }
}

class _ShimmerPillPaint extends StatelessWidget {
  const _ShimmerPillPaint({
    required this.color,
    required this.width,
    required this.height,
    required this.borderRadius,
  });

  final Color color;
  final double width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final base = color.withValues(alpha: (color.a * 0.34).clamp(0.0, 1.0));
    final highlight = color.withValues(alpha: color.a.clamp(0.0, 1.0));
    return SizedBox(
      width: width,
      height: height,
      child: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(borderRadius),
        child: CustomPaint(
          painter: _InlineShimmerPainter(
            progress: KineticShimmerHost.progressOf(context),
            baseColor: base,
            highlightColor: highlight,
          ),
        ),
      ),
    );
  }
}

class _InlineShimmerPainter extends CustomPainter {
  const _InlineShimmerPainter({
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
    canvas.drawRect(bounds, Paint()..color = baseColor);
    final active = progress;
    if (active == null) {
      // Static calm pill highlight for reduce-motion and widget tests.
      final pillRect = Rect.fromLTWH(
        size.width * 0.22,
        0,
        size.width * 0.56,
        size.height,
      );
      final rrect = RRect.fromRectAndRadius(
        pillRect,
        Radius.circular(size.height / 2),
      );
      canvas.drawRRect(rrect, Paint()..color = highlightColor);
      return;
    }
    final sweepWidth = size.width * 0.52;
    final dx = (size.width + sweepWidth) * active - sweepWidth;
    final rect = Rect.fromLTWH(dx, 0, sweepWidth, size.height);
    final clear = highlightColor.withValues(alpha: 0.0);
    final shader = LinearGradient(
      colors: [clear, highlightColor, clear],
      stops: const [0.0, 0.5, 1.0],
    ).createShader(rect);
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawRect(rect, Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _InlineShimmerPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.highlightColor != highlightColor;
}
