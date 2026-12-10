import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/widgets.dart';

const Color _kThumbWhite = Color(0xFFFFFFFF);
const Color _kThumbBlack = Color(0xFF000000);
const Color _kThumbTransparent = Color(0x00000000);

class KineticGlassThumb extends StatelessWidget {
  const KineticGlassThumb({
    super.key,
    required this.width,
    required this.height,
    required this.lifted,
    required this.dark,
    required this.opaqueOnly,
    required this.borderControl,
    required this.duration,
  });

  final double width;
  final double height;
  final bool lifted;
  final bool dark;
  final bool opaqueOnly;
  final Color borderControl;
  final Duration duration;

  BoxDecoration _buildRestingDecoration(double radius) {
    return BoxDecoration(
      color: _kThumbWhite,
      borderRadius: BorderRadius.circular(radius),
      border: opaqueOnly ? Border.all(color: borderControl, width: 1.2) : null,
      boxShadow: opaqueOnly
          ? null
          : [
              BoxShadow(
                color: _kThumbBlack.withValues(alpha: dark ? 0.34 : 0.16),
                blurRadius: 6.0,
                offset: const Offset(0.0, 2.0),
              ),
              BoxShadow(
                color: _kThumbBlack.withValues(alpha: dark ? 0.18 : 0.08),
                blurRadius: 1.5,
                offset: const Offset(0.0, 0.5),
              ),
            ],
    );
  }

  BoxDecoration _buildLensDecoration(double radius) {
    final baseAlpha = dark ? 0.30 : 0.38;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _kThumbWhite.withValues(alpha: baseAlpha + 0.16),
          _kThumbWhite.withValues(alpha: baseAlpha * 0.52),
          _kThumbWhite.withValues(alpha: baseAlpha + 0.08),
        ],
        stops: const [0.0, 0.52, 1.0],
      ),
      boxShadow: [
        BoxShadow(
          color: _kThumbBlack.withValues(alpha: dark ? 0.38 : 0.18),
          blurRadius: 12.0,
          offset: const Offset(0.0, 4.0),
        ),
        BoxShadow(
          color: _kThumbWhite.withValues(alpha: dark ? 0.12 : 0.32),
          blurRadius: 3.0,
          spreadRadius: -1.0,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = height / 2.0;
    final showLens = lifted && !opaqueOnly;
    return AnimatedContainer(
      duration: duration,
      curve: lifted ? Curves.easeOutCubic : Curves.easeOutBack,
      width: width,
      height: height,
      decoration: showLens
          ? _buildLensDecoration(radius)
          : _buildRestingDecoration(radius),
      child: showLens
          ? CustomPaint(
              painter: _GlassLensRimPainter(radius: radius, dark: dark),
            )
          : null,
    );
  }
}

class _GlassLensRimPainter extends CustomPainter {
  const _GlassLensRimPainter({required this.radius, required this.dark});

  final double radius;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 4.0 || size.height < 4.0) {
      return;
    }
    final outerRect = (Offset.zero & size).deflate(0.6);
    final outer = RRect.fromRectAndRadius(outerRect, Radius.circular(radius));
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          _kThumbWhite.withValues(alpha: dark ? 0.78 : 0.96),
          _kThumbWhite.withValues(alpha: dark ? 0.24 : 0.42),
          _kThumbBlack.withValues(alpha: dark ? 0.22 : 0.12),
          _kThumbWhite.withValues(alpha: dark ? 0.62 : 0.86),
        ],
        stops: const [0.0, 0.36, 0.68, 1.0],
      ).createShader(outerRect);
    canvas.drawRRect(outer, rimPaint);

    final glintRect = Rect.fromLTWH(
      size.width * 0.18,
      2.0,
      size.width * 0.64,
      size.height * 0.28,
    );
    final glint = RRect.fromRectAndRadius(
      glintRect,
      Radius.circular(glintRect.height / 2.0),
    );
    final glintPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _kThumbWhite.withValues(alpha: dark ? 0.46 : 0.68),
          _kThumbTransparent,
        ],
      ).createShader(glintRect);
    canvas.drawRRect(glint, glintPaint);
  }

  @override
  bool shouldRepaint(covariant _GlassLensRimPainter oldDelegate) =>
      oldDelegate.radius != radius || oldDelegate.dark != dark;
}

Color resolveKineticControlTrackColor(KineticColors colors) =>
    colors.isDark ? const Color(0x52787880) : const Color(0x29787880);
