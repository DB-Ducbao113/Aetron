import 'dart:math' as math;

import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_hero_cache.dart';
import 'package:fitness_exercise_application/features/onboarding/presentation/widgets/welcome_page_data.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class WelcomeHeroView extends StatefulWidget {
  const WelcomeHeroView({
    super.key,
    required this.data,
    required this.height,
    required this.animation,
  });

  final WelcomePageData data;
  final double height;
  final Animation<double> animation;

  @override
  State<WelcomeHeroView> createState() => _WelcomeHeroViewState();
}

class _WelcomeHeroViewState extends State<WelcomeHeroView> {
  final WelcomeHeroCache _cache = WelcomeHeroCache();

  @override
  void dispose() {
    _cache.dispose();
    super.dispose();
  }

  Color _resolveTint(KineticColors colors) => switch (widget.data.heroType) {
    WelcomeHeroType.runner => colors.secondary,
    WelcomeHeroType.tracking => colors.primary,
    WelcomeHeroType.analysis => colors.tertiary,
    WelcomeHeroType.achievements => colors.primary,
  };

  Widget _buildBackdrop(Color tint, bool isDark) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: RadialGradient(
        radius: 0.50,
        stops: const [0.0, 0.52, 1.0],
        colors: [
          tint.withValues(alpha: isDark ? 0.22 : 0.16),
          tint.withValues(alpha: isDark ? 0.08 : 0.05),
          tint.withValues(alpha: 0.0),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isDark = colors.isDark;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final flatGlow =
        highContrast || NativeLiquidGlass.reduceTransparencyOf(context);
    final safeHeight = widget.height.isFinite
        ? math.max(88.0, widget.height)
        : 160.0;
    final ringColor = highContrast
        ? colors.borderControl
        : colors.primary.withValues(alpha: isDark ? 0.34 : 0.24);
    final backdrop = flatGlow
        ? const SizedBox.shrink()
        : _buildBackdrop(_resolveTint(colors), isDark);
    final discDecoration = BoxDecoration(
      shape: BoxShape.circle,
      color: flatGlow
          ? colors.surface1
          : colors.surface1.withValues(alpha: 0.90),
      border: Border.all(color: ringColor, width: highContrast ? 1.5 : 1.0),
    );
    final painter = _WelcomeHeroPainter(
      cache: _cache,
      animation: widget.animation,
      heroType: widget.data.heroType,
      primary: colors.primary,
      secondary: colors.secondary,
      tertiary: colors.tertiaryText,
      ringColor: ringColor,
      flatGlow: flatGlow,
    );

    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox(
            height: safeHeight,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final minSide = math.min(constraints.maxWidth, safeHeight);
                final safeSide = minSide.isFinite ? minSide : safeHeight;
                final iconSize = (safeSide * 0.145).clamp(24.0, 52.0);
                final discSize = (iconSize * 1.72).clamp(44.0, 84.0);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(child: backdrop),
                    CustomPaint(painter: painter),
                    Center(
                      child: SizedBox.square(
                        dimension: discSize,
                        child: DecoratedBox(
                          decoration: discDecoration,
                          child: Center(
                            child: BladeIcon(
                              widget.data.centerIcon,
                              size: iconSize,
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeHeroPainter extends CustomPainter {
  _WelcomeHeroPainter({
    required this.cache,
    required this.animation,
    required this.heroType,
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.ringColor,
    required this.flatGlow,
  }) : super(repaint: animation);

  final WelcomeHeroCache cache;
  final Animation<double> animation;
  final WelcomeHeroType heroType;
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color ringColor;
  final bool flatGlow;

  @override
  void paint(Canvas canvas, Size size) {
    cache.prepare(
      size: size,
      primary: primary,
      secondary: secondary,
      tertiary: tertiary,
      ringColor: ringColor,
      flatGlow: flatGlow,
    );
    if (!cache.ready) {
      return;
    }
    final raw = animation.value;
    final progress = raw.isFinite ? raw.clamp(0.0, 1.0) : 0.25;
    final center = cache.center;
    final radius = cache.radius;
    if (!flatGlow) {
      canvas.drawCircle(center, radius * 1.55, cache.glowPaint);
    }
    for (final scale in WelcomeHeroCache.ringScales) {
      canvas.drawCircle(center, radius * scale, cache.ringPaint);
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * math.pi * 2.0);
    canvas.drawCircle(Offset.zero, radius * 1.16, cache.sweepPaint);
    canvas.restore();
    switch (heroType) {
      case WelcomeHeroType.runner:
        _paintStride(canvas, center, radius, progress);
      case WelcomeHeroType.tracking:
        _paintRoute(canvas, progress);
      case WelcomeHeroType.analysis:
        _paintChart(canvas, center, radius, progress);
      case WelcomeHeroType.achievements:
        _paintAchievement(canvas, center, radius, progress);
    }
  }

  void _paintStride(Canvas c, Offset center, double radius, double progress) {
    final shift = math.sin(progress * math.pi * 2.0) * 0.14;
    const sweep = math.pi * 0.56;
    c.drawArc(
      cache.arcRect,
      -math.pi * 0.78 + shift,
      sweep,
      false,
      cache.arcSecondaryPaint,
    );
    c.drawArc(
      cache.arcRect,
      math.pi * 0.22 + shift,
      sweep,
      false,
      cache.arcPrimaryPaint,
    );
    final orbit = radius * 1.28;
    for (var i = 0; i < 2; i++) {
      final base = i == 0 ? -math.pi * 0.5 : math.pi * 0.5;
      final angle = base + progress * math.pi * 2.0;
      final dot = Offset(
        center.dx + math.cos(angle) * orbit,
        center.dy + math.sin(angle) * orbit,
      );
      c.drawCircle(dot, 3.4, cache.dotPaint);
    }
  }

  void _paintRoute(Canvas c, double progress) {
    c.drawPath(cache.routePath, cache.routeHaloPaint);
    c.drawPath(cache.routePath, cache.routePaint);
    if (cache.routeSamples.isEmpty) {
      return;
    }
    for (final offset in WelcomeHeroCache.routeMarkerOffsets) {
      c.drawCircle(
        cache.sampleRouteMarker(offset + progress),
        4.0,
        cache.dotPaint,
      );
    }
  }

  void _paintChart(Canvas c, Offset center, double radius, double progress) {
    final baseY = center.dy + radius * 0.54;
    for (var i = 0; i < 6; i++) {
      final x = center.dx - radius * 0.75 + i * radius * 0.3;
      final wave = (math.sin(progress * math.pi * 2.0 + i) + 1.0) * 0.5;
      final barHeight = radius * (0.28 + 0.48 * wave);
      c.drawLine(
        Offset(x, baseY),
        Offset(x, baseY - barHeight),
        cache.barPaint,
      );
    }
    cache.chartPath
      ..reset()
      ..moveTo(center.dx - radius, center.dy + radius * 0.24);
    for (var i = 1; i <= 5; i++) {
      final x = center.dx - radius + i * radius * 0.4;
      final dy = math.sin(progress * math.pi * 2.0 + i) * radius * 0.24;
      cache.chartPath.lineTo(x, center.dy + dy);
    }
    c.drawPath(cache.chartPath, cache.linePaint);
  }

  void _paintAchievement(
    Canvas c,
    Offset center,
    double radius,
    double progress,
  ) {
    cache.starPath.reset();
    final wobble = math.sin(progress * math.pi * 2.0) * 0.14;
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? radius * 0.56 : radius * 0.28;
      final angle = -math.pi * 0.5 + i * math.pi / 5.0 + wobble;
      final dx = center.dx + math.cos(angle) * r;
      final dy = center.dy + math.sin(angle) * r;
      if (i == 0) {
        cache.starPath.moveTo(dx, dy);
      } else {
        cache.starPath.lineTo(dx, dy);
      }
    }
    cache.starPath.close();
    c.drawPath(cache.starPath, cache.medalPaint);
    c.drawCircle(center, radius * 0.76, cache.innerCirclePaint);
  }

  @override
  bool shouldRepaint(covariant _WelcomeHeroPainter oldDelegate) =>
      oldDelegate.heroType != heroType ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary ||
      oldDelegate.tertiary != tertiary ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.flatGlow != flatGlow ||
      oldDelegate.animation != animation ||
      oldDelegate.cache != cache;
}
