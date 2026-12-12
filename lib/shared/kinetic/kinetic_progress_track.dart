import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class KineticProgressTrack extends StatelessWidget {
  const KineticProgressTrack({
    super.key,
    required this.progress,
    this.height = 7.0,
    this.fillColor,
    this.fillGradient,
    this.trackColor,
    this.duration = KineticTokens.animSlowest,
  });

  final double progress;
  final double height;
  final Color? fillColor;
  final Gradient? fillGradient;
  final Color? trackColor;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final clamped = progress.isFinite
        ? progress.clamp(0.0, 1.0).toDouble()
        : 0.0;
    final resolvedDuration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : duration;
    final radius = BorderRadius.circular(KineticTokens.radiusPill);
    final defaultTrack = colors.isDark
        ? const Color(0x47787880)
        : const Color(0x24787880);
    final resolvedTrack = trackColor ?? defaultTrack;
    final border = colors.highContrast
        ? Border.all(color: colors.borderControl, width: 1.0)
        : null;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: resolvedTrack,
        borderRadius: radius,
        border: border,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: resolvedDuration,
            curve: KineticTokens.animCurve,
            widthFactor: clamped,
            heightFactor: 1.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: fillGradient == null
                    ? (fillColor ?? colors.accentFill)
                    : null,
                gradient: fillGradient,
                borderRadius: radius,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}
