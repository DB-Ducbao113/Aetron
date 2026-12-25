import 'package:fitness_exercise_application/features/profile/domain/entities/achievement_badge.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/achievement_tier_palette.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/medal_touch_tilt.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/achievements/sculpted_medal_painter.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

class AchievementMedallion extends StatelessWidget {
  const AchievementMedallion({
    super.key,
    required this.badge,
    this.size = 80,
    this.animateEntrance = false,
    this.heroTag,
  });

  final AchievementBadge badge;
  final double size;
  final bool animateEntrance;
  final String? heroTag;

  Widget _buildShineSweep(double sweep) {
    return Positioned(
      top: size * 0.035,
      width: size * 0.88,
      height: size * 0.88,
      child: IgnorePointer(
        child: ClipOval(
          child: FractionalTranslation(
            translation: Offset(2.4 * sweep - 1.2, 0),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1, -0.45),
                  end: Alignment(1, 0.45),
                  colors: [
                    Colors.transparent,
                    Color(0x00FFFFFF),
                    Color(0x88FFFFFF),
                    Color(0x00FFFFFF),
                    Colors.transparent,
                  ],
                  stops: [0, 0.36, 0.5, 0.64, 1],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLockCorner(BuildContext context, KineticColors colors) {
    return Positioned(
      right: 0,
      bottom: 0,
      child: Container(
        width: size * 0.27,
        height: size * 0.27,
        decoration: BoxDecoration(
          color: colors.glassInnerSurface(context, subtle: true),
          shape: BoxShape.circle,
          border: Border.all(
            color: colors.glassInnerBorder(context, strong: true),
          ),
        ),
        child: Center(
          child: BladeIcon(
            BladeIconName.lock,
            size: size * 0.14,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildMedal(BuildContext context, bool reduceMotion) {
    final colors = context.kinetic;
    final palette = tierMetalPaletteFor(badge.tier);
    final unlocked = badge.isUnlocked;
    final metal = unlocked ? palette.primary : colors.textMuted;
    final dark = unlocked ? palette.secondary : colors.surface3;
    final rim = Color.lerp(metal, Colors.white, unlocked ? 0.68 : 0.10)!;
    final edge = Color.lerp(dark, Colors.black, 0.60)!;
    final face = Color.lerp(metal, dark, 0.52)!;
    final glint = Color.lerp(rim, Colors.white, unlocked ? 0.62 : 0.08)!;
    final glyph = badgeIconFor(badge.id, badge.category);
    final glyphSize = size * 0.43;

    final disc = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: SculptedMedalPainter(
                    metal: metal,
                    dark: dark,
                    rim: rim,
                    edge: edge,
                    face: face,
                    unlocked: unlocked,
                    tier: badge.tier,
                  ),
                ),
              ),
            ),
            Positioned(
              top: size * 0.035,
              width: size * 0.88,
              height: size * 0.88,
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (unlocked) ...[
                      Transform.translate(
                        offset: Offset(0, size * 0.026),
                        child: BladeIcon(glyph, size: glyphSize, color: edge),
                      ),
                      Transform.translate(
                        offset: Offset(-size * 0.006, -size * 0.008),
                        child: BladeIcon(glyph, size: glyphSize, color: glint),
                      ),
                    ],
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (bounds) => LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [glint, rim, metal, rim, face],
                        stops: const [0, 0.2, 0.52, 0.76, 1],
                      ).createShader(bounds),
                      child: BladeIcon(
                        glyph,
                        size: glyphSize,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!unlocked) _buildLockCorner(context, colors),
          ],
        ),
      ),
    );
    final tag = heroTag;
    if (tag == null || reduceMotion) {
      return disc;
    }
    return Hero(tag: tag, child: disc);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final medal = _buildMedal(context, reduceMotion);
    if (!animateEntrance || reduceMotion) {
      return medal;
    }

    return MedalTouchTilt(
      size: size,
      enabled: badge.isUnlocked,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 950),
        child: medal,
        builder: (context, progress, child) {
          final turn = Curves.easeOutCubic.transform(progress);
          final scale = 0.76 + 0.24 * Curves.easeOutBack.transform(progress);
          final sweep = ((progress - 0.23) / 0.64).clamp(0.0, 1.0).toDouble();
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.003)
              ..rotateY(-1.05 * (1 - turn))
              ..rotateX(0.30 * (1 - turn)),
            child: Transform.scale(
              scale: scale,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  child!,
                  if (badge.isUnlocked && sweep > 0 && sweep < 1)
                    _buildShineSweep(sweep),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
