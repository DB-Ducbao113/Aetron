import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

class KineticGradients {
  const KineticGradients._();

  static LinearGradient primaryButton(
    KineticColors c, {
    bool translucent = false,
  }) {
    if (c.highContrast) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [c.accentFill, c.accentFill],
      );
    }
    final top = c.isDark ? const Color(0xFF2264B9) : const Color(0xFF1261CC);
    final mid = c.isDark ? const Color(0xFF2161B5) : c.accentFill;
    final bot = c.isDark ? const Color(0xFF19519B) : const Color(0xFF0A469B);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: translucent
          ? [
              top.withValues(alpha: 0.92),
              mid.withValues(alpha: 0.95),
              bot.withValues(alpha: 0.98),
            ]
          : [top, mid, bot],
      stops: const [0.0, 0.52, 1.0],
    );
  }

  static LinearGradient shareCardBlue(KineticColors c) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [c.shareBlueStart, c.shareBlueEnd],
  );

  static LinearGradient heroMesh(KineticColors c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      c.primaryTint.withValues(alpha: c.isDark ? 0.45 : 0.65),
      c.background,
    ],
    stops: const [0.0, 1.0],
  );

  static LinearGradient sceneWash(KineticColors c, Color base) =>
      LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [base.withValues(alpha: 0.22), c.surface2],
        stops: const [0.0, 1.0],
      );

  static LinearGradient scrimBottom(KineticColors c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.black.withValues(alpha: 0.0),
      Colors.black.withValues(alpha: c.isDark ? 0.72 : 0.65),
    ],
    stops: const [0.4, 1.0],
  );

  static LinearGradient scrimTop(KineticColors c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      c.background.withValues(alpha: 0.72),
      c.background.withValues(alpha: 0.0),
    ],
    stops: const [0.0, 0.55],
  );

  static LinearGradient hudSurface(KineticColors c) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      c.surface1.withValues(alpha: KineticTokens.scaleGlassAlpha(0.96)),
      c.surface1.withValues(alpha: KineticTokens.scaleGlassAlpha(0.92)),
    ],
  );
}
