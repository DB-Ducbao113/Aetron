import 'dart:math' as math;

import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

Duration analyticsMotionDuration(BuildContext context, Duration duration) =>
    NativeLiquidGlass.reduceMotionOf(context) ? Duration.zero : duration;

bool analyticsHighContrastOf(BuildContext context, KineticColors colors) =>
    colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);

Widget wrapAnalyticsDataTable({
  required BuildContext context,
  required KineticColors colors,
  required Widget child,
}) {
  final highContrast = analyticsHighContrastOf(context, colors);
  final radius = BorderRadius.circular(KineticTokens.radiusMD);
  final captionSize = KineticTypography.caption.fontSize ?? 11.0;
  final textScale =
      MediaQuery.textScalerOf(context).scale(captionSize) / captionSize;
  final insideGlass = GlassSurfaceScope.isInsideGlass(context);
  final fill = insideGlass
      ? colors.glassInnerSurface(context, subtle: true)
      : colors.surface2.withValues(alpha: colors.isDark ? 0.55 : 0.65);

  return DecoratedBox(
    decoration: BoxDecoration(
      color: fill,
      borderRadius: radius,
      border: Border.all(
        color: highContrast
            ? colors.borderControl
            : colors.glassInnerBorder(context),
        width: highContrast ? 1.5 : 0.5,
      ),
    ),
    child: ClipRRect(
      borderRadius: radius,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final needsScroll = textScale >= 1.4 && constraints.maxWidth < 360;
          if (!needsScroll) {
            return child;
          }
          final tableWidth = math.max(constraints.maxWidth, 260.0 * textScale);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: tableWidth, child: child),
          );
        },
      ),
    ),
  );
}
