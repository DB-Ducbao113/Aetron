import 'package:fitness_exercise_application/shared/kinetic/kinetic_color_values.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

extension KineticSemanticColors on KineticColors {
  Color get borderControlOnSurface2 {
    if (highContrast) {
      return borderControl;
    }
    return isDark ? const Color(0xFF6B8299) : const Color(0xFF718296);
  }

  Color get offlineBanner => tertiaryText;

  Color get offlineBannerFill => tertiary.withValues(alpha: 0.12);

  Color get offlineBannerBorder {
    if (highContrast) {
      return isDark ? const Color(0xFFF6DB9E) : const Color(0xFF78350F);
    }
    return isDark
        ? const Color(0xFFEFCB82).withValues(alpha: 0.65)
        : const Color(0xFF92400E).withValues(alpha: 0.65);
  }

  Color get dockGlassSurface {
    if (highContrast) {
      return isDark ? const Color(0xFF13202E) : const Color(0xFFFFFFFF);
    }
    return isDark
        ? const Color(
            0xFF26394E,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0.82))
        : const Color(
            0xFFF0F6FF,
          ).withValues(alpha: KineticTokens.scaleGlassAlpha(0.85));
  }

  Color get recessedPill {
    if (highContrast) {
      return isDark ? const Color(0xFF13202E) : const Color(0xFFFFFFFF);
    }
    return isDark
        ? Colors.black.withValues(alpha: 0.46)
        : Colors.white.withValues(alpha: KineticTokens.scaleGlassAlpha(0.90));
  }

  Color glassInnerSurface(BuildContext context, {bool subtle = false}) {
    final forceOpaque =
        highContrast ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    if (forceOpaque || !GlassSurfaceScope.isInsideGlass(context)) {
      return subtle ? surface2 : surface1;
    }
    if (isDark) {
      return Colors.white.withValues(alpha: subtle ? 0.06 : 0.10);
    }
    return Colors.white.withValues(alpha: subtle ? 0.28 : 0.46);
  }

  Color glassInnerBorder(BuildContext context, {bool strong = false}) {
    final forceOpaque =
        highContrast ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    if (forceOpaque || !GlassSurfaceScope.isInsideGlass(context)) {
      return strong ? borderStrong : borderSubtle;
    }
    if (isDark) {
      return Colors.white.withValues(alpha: strong ? 0.22 : 0.14);
    }
    return Color.fromRGBO(60, 60, 67, strong ? 0.18 : 0.11);
  }

  Color glassInnerTint(
    BuildContext context,
    Color accent, {
    required Color opaqueFallback,
  }) {
    final forceOpaque =
        highContrast ||
        NativeLiquidGlass.increaseContrastOf(context) ||
        NativeLiquidGlass.reduceTransparencyOf(context);
    if (forceOpaque || !GlassSurfaceScope.isInsideGlass(context)) {
      return opaqueFallback;
    }
    return accent.withValues(alpha: isDark ? 0.20 : 0.12);
  }

  Color get goalTealText {
    if (highContrast) {
      return isDark ? const Color(0xFF99F6E4) : const Color(0xFF084D47);
    }
    return isDark ? const Color(0xFF5EEAD4) : const Color(0xFF0D6A63);
  }

  Color get goalSkyText {
    if (highContrast) {
      return isDark ? const Color(0xFFBAE6FD) : const Color(0xFF075985);
    }
    return isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1);
  }

  Color get nearWindow {
    if (highContrast) {
      return isDark ? const Color(0xFFA5F3FC) : const Color(0xFF0E4455);
    }
    return isDark ? const Color(0xFF67E8F9) : const Color(0xFF155E75);
  }

  Color get phaseCooldown => nearWindow;

  Color get splitFastest {
    if (highContrast) {
      return isDark ? const Color(0xFFB8D6FF) : const Color(0xFF093E8A);
    }
    return isDark ? const Color(0xFF93BFFF) : const Color(0xFF0B4CA8);
  }

  Color get splitNormal => isDark
      ? const Color(0xFF93BFFF).withValues(alpha: 0.55)
      : const Color(0xFF1166DB).withValues(alpha: 0.75);

  Color get storyBar => isDark
      ? const Color(0xFF93BFFF).withValues(alpha: 0.55)
      : const Color(0xFF1166DB).withValues(alpha: 0.72);

  Color get mixRun =>
      isDark ? const Color(0xFF52ADFF) : const Color(0xFF0E58BE);

  Color get mixCycle =>
      isDark ? const Color(0xFF6361EA) : const Color(0xFF27236E);

  Color get mixCycleText =>
      isDark ? const Color(0xFFA5B4FC) : const Color(0xFF27236E);

  Color get mixWalk =>
      isDark ? const Color(0xFFFFD46E) : const Color(0xFFD97706);

  Color get mixWalkText =>
      isDark ? const Color(0xFFFFD46E) : const Color(0xFF92400E);

  Color get phaseSprintStrip =>
      isDark ? const Color(0xFF9E2806) : const Color(0xFF360A04);

  Color get phaseWarmupStrip =>
      isDark ? const Color(0xFF291A72) : const Color(0xFF3F2EA3);

  Color get phaseRunStrip =>
      isDark ? const Color(0xFF1E84FA) : const Color(0xFF0072E5);

  Color get phaseWalkStrip =>
      isDark ? const Color(0xFF3EE084) : const Color(0xFF1AC766);

  Color get phaseCooldownStrip =>
      isDark ? const Color(0xFFDCF7FF) : const Color(0xFFA2E4F7);

  Color get phaseSprintInk =>
      isDark ? const Color(0xFFFF9466) : const Color(0xFFB92B00);

  Color get phaseWarmupInk =>
      isDark ? const Color(0xFFC8B0FF) : const Color(0xFF5B21B6);

  Color get phaseRunInk =>
      isDark ? const Color(0xFF93BFFF) : const Color(0xFF0E58BE);

  Color get phaseWalkInk =>
      isDark ? const Color(0xFF4ADE80) : const Color(0xFF166534);

  Color get phaseCooldownInk =>
      isDark ? const Color(0xFF67E8F9) : const Color(0xFF155E75);

  Color get streakSpark =>
      isDark ? const Color(0xFFFDBA74) : const Color(0xFF8A4004);

  Color get streakSparkFill =>
      isDark ? const Color(0xFFFF9F43) : const Color(0xFF9A4A06);

  Color get streakInferno =>
      isDark ? const Color(0xFFFB923C) : const Color(0xFF9A3412);

  Color get streakInfernoFill =>
      isDark ? const Color(0xFFFF7A00) : const Color(0xFFC2410C);

  Color get streakTitan =>
      isDark ? const Color(0xFFFDA4AF) : const Color(0xFF9F1239);

  Color get streakSupernova =>
      isDark ? const Color(0xFFC084FC) : const Color(0xFF7E22CE);

  Color get shareBlueStart => const Color(0xFF0052B4);

  Color get shareBlueEnd => const Color(0xFF003E91);

  Color get shareCleanAccent => const Color(0xFF0E58BE);
}
