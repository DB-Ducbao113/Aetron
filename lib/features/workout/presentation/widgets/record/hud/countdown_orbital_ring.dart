import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class CountdownOrbitalRing extends StatelessWidget {
  const CountdownOrbitalRing({
    super.key,
    required this.countdown,
    required this.totalSeconds,
    required this.tickProgress,
    required this.accent,
    required this.isLockingGps,
    required this.isVi,
    required this.reduceMotion,
    required this.highContrast,
  });

  final int countdown;
  final int totalSeconds;
  final double tickProgress;
  final Color accent;
  final bool isLockingGps;
  final bool isVi;
  final bool reduceMotion;
  final bool highContrast;

  double _resolveSweepFraction() {
    if (countdown <= 0 || totalSeconds <= 0) {
      return 1.0;
    }
    final safeTick = safeUnitProgress(tickProgress, 1.0);
    final elapsedSteps = (totalSeconds - countdown).toDouble();
    final fractional = reduceMotion
        ? elapsedSteps + 1.0
        : elapsedSteps + safeTick;
    return safeUnitProgress(fractional, totalSeconds);
  }

  Widget _buildCenterValue(KineticColors colors, TargetPlatform platform) {
    if (isLockingGps) {
      return KineticLoadingIndicator(color: accent, width: 56, height: 10);
    }
    final isNumber = countdown > 0;
    final goLabel = isVi ? 'Bắt đầu' : 'Start';
    final label = isNumber ? '$countdown' : goLabel;
    final duration = reduceMotion
        ? KineticTokens.reducedCrossfadeDuration
        : const Duration(milliseconds: 220);

    final textStyle = isNumber
        ? KineticTypography.tabular(
            KineticTypography.metricMega.copyWith(
              fontSize: 86,
              color: colors.textPrimary,
              letterSpacing: -3.2,
            ),
            platform: platform,
          )
        : KineticTypography.displayLarge.copyWith(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
            letterSpacing: -0.6,
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: AnimatedSwitcher(
        duration: duration,
        transitionBuilder: (child, animation) =>
            _buildTransition(child, animation),
        child: FittedBox(
          key: ValueKey<int>(countdown),
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, style: textStyle),
        ),
      ),
    );
  }

  Widget _buildTransition(Widget child, Animation<double> animation) {
    if (reduceMotion) {
      return FadeTransition(opacity: animation, child: child);
    }
    final scale = Tween<double>(begin: 0.88, end: 1.0).animate(animation);
    return ScaleTransition(
      scale: scale,
      child: FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final trackColor = highContrast ? colors.borderControl : colors.surface3;
    final sweepFraction = _resolveSweepFraction();
    final fillColor = accent.withValues(alpha: colors.isDark ? 0.12 : 0.08);

    return SizedBox.square(
      dimension: 204,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _CountdownArcPainter(
                  progress: sweepFraction,
                  trackColor: trackColor,
                  fillColor: fillColor,
                  arcColor: accent,
                  strokeWidth: highContrast ? 6.0 : 5.0,
                ),
              ),
            ),
          ),
          _buildCenterValue(colors, platform),
        ],
      ),
    );
  }
}

class _CountdownArcPainter extends CustomPainter {
  const _CountdownArcPainter({
    required this.progress,
    required this.trackColor,
    required this.fillColor,
    required this.arcColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color fillColor;
  final Color arcColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (!side.isFinite || side <= strokeWidth * 2) {
      return;
    }
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (side - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawCircle(
      center,
      radius - strokeWidth * 0.5,
      Paint()..color = fillColor,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );
    final clamped = safeUnitProgress(progress, 1.0);
    if (clamped <= 0.001) {
      return;
    }
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * clamped,
      false,
      Paint()
        ..color = arcColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.fillColor != fillColor ||
      oldDelegate.arcColor != arcColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
