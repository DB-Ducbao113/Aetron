import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_thumb.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/widgets.dart';

const double kineticSliderRestingTrackH = 5.0;
const double kineticSliderActiveTrackH = 7.5;
const double kineticSliderRestingThumbW = 28.0;
const double kineticSliderRestingThumbH = 18.0;
const double kineticSliderActiveThumbW = 34.0;
const double kineticSliderActiveThumbH = 22.0;
const double kineticSliderTrackInset = kineticSliderActiveThumbW / 2.0;

Widget buildKineticSliderSurface({
  required KineticColors colors,
  required double width,
  required double visualT,
  required double? visualNeutral,
  required bool isRtl,
  required int? divisions,
  required Color? activeColor,
  required bool lifted,
  required bool highContrast,
  required bool opaqueOnly,
  required bool showFocusRing,
  required Duration duration,
}) {
  final usable = math.max(0.0, width - kineticSliderTrackInset * 2.0);
  final slotLeft =
      kineticSliderTrackInset +
      visualT * usable -
      kineticSliderActiveThumbW / 2.0;
  final tickColor = colors.isDark
      ? const Color(0x5CFFFFFF)
      : const Color(0x4D3C3C43);
  final track = Stack(
    alignment: Alignment.centerLeft,
    clipBehavior: Clip.none,
    children: [
      Positioned.fill(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
            end: lifted
                ? kineticSliderActiveTrackH
                : kineticSliderRestingTrackH,
          ),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (_, trackHeight, _) => CustomPaint(
            painter: KineticSliderTrackPainter(
              inset: kineticSliderTrackInset,
              trackHeight: trackHeight,
              progress: visualT,
              neutral: visualNeutral,
              isRtl: isRtl,
              divisions: divisions,
              activeColor: activeColor ?? colors.accentFill,
              inactiveColor: resolveKineticControlTrackColor(colors),
              tickColor: tickColor,
              borderColor: highContrast ? colors.borderControl : null,
            ),
          ),
        ),
      ),
      Positioned(
        left: slotLeft,
        width: kineticSliderActiveThumbW,
        child: Center(
          child: KineticGlassThumb(
            width: lifted
                ? kineticSliderActiveThumbW
                : kineticSliderRestingThumbW,
            height: lifted
                ? kineticSliderActiveThumbH
                : kineticSliderRestingThumbH,
            lifted: lifted,
            dark: colors.isDark,
            opaqueOnly: opaqueOnly,
            borderControl: colors.borderControl,
            duration: duration,
          ),
        ),
      ),
    ],
  );
  if (!showFocusRing) {
    return track;
  }
  final ringColor = highContrast ? colors.borderControl : colors.primary;
  return DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
      border: Border.all(color: ringColor, width: 2.0),
    ),
    child: track,
  );
}

class KineticSliderTrackPainter extends CustomPainter {
  const KineticSliderTrackPainter({
    required this.inset,
    required this.trackHeight,
    required this.progress,
    required this.neutral,
    required this.isRtl,
    required this.divisions,
    required this.activeColor,
    required this.inactiveColor,
    required this.tickColor,
    required this.borderColor,
  });

  final double inset;
  final double trackHeight;
  final double progress;
  final double? neutral;
  final bool isRtl;
  final int? divisions;
  final Color activeColor;
  final Color inactiveColor;
  final Color tickColor;
  final Color? borderColor;

  void _paintActiveSpan(
    Canvas canvas,
    RRect fullRRect,
    double usable,
    double top,
    Radius radius,
  ) {
    final anchor = neutral ?? (isRtl ? 1.0 : 0.0);
    final startX = inset + math.min(anchor, progress) * usable;
    final endX = inset + math.max(anchor, progress) * usable;
    if (endX - startX <= 0.5) {
      return;
    }
    final activeRect = Rect.fromLTRB(startX, top, endX, top + trackHeight);
    canvas.save();
    canvas.clipRRect(fullRRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(activeRect, radius),
      Paint()..color = activeColor,
    );
    canvas.restore();
  }

  void _paintTicks(Canvas canvas, double usable, double centerY) {
    final count = divisions;
    if (count == null || count <= 1) {
      return;
    }
    final tickPaint = Paint()..color = tickColor;
    final tickRadius = (trackHeight * 0.24).clamp(1.0, 2.0);
    for (var i = 1; i < count; i++) {
      final x = inset + (i / count) * usable;
      canvas.drawCircle(Offset(x, centerY), tickRadius, tickPaint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final usable = math.max(0.0, size.width - inset * 2.0);
    if (usable <= 0.0) {
      return;
    }
    final top = (size.height - trackHeight) / 2.0;
    final centerY = size.height / 2.0;
    final radius = Radius.circular(trackHeight / 2.0);
    final fullRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, top, usable, trackHeight),
      radius,
    );
    canvas.drawRRect(fullRRect, Paint()..color = inactiveColor);
    _paintActiveSpan(canvas, fullRRect, usable, top, radius);
    _paintTicks(canvas, usable, centerY);
    if (neutral != null) {
      final nx = inset + neutral! * usable;
      canvas.drawCircle(
        Offset(nx, centerY),
        (trackHeight * 0.34).clamp(1.5, 2.8),
        Paint()..color = activeColor,
      );
    }
    if (borderColor != null) {
      canvas.drawRRect(
        fullRRect,
        Paint()
          ..color = borderColor!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }
  }

  @override
  bool shouldRepaint(covariant KineticSliderTrackPainter oldDelegate) =>
      oldDelegate.inset != inset ||
      oldDelegate.trackHeight != trackHeight ||
      oldDelegate.progress != progress ||
      oldDelegate.neutral != neutral ||
      oldDelegate.isRtl != isRtl ||
      oldDelegate.divisions != divisions ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.tickColor != tickColor ||
      oldDelegate.borderColor != borderColor;
}
