import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_geometry.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_painters.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_wordmark_painter.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:flutter/material.dart';

bool _resolveLogoDarkMode(BuildContext context, bool? forceDark) {
  if (forceDark != null) {
    return forceDark;
  }
  final kinetic = Theme.of(context).extension<KineticColors>();
  if (kinetic != null) {
    return kinetic.isDark;
  }
  return Theme.of(context).brightness == Brightness.dark;
}

double _positiveOr(double value, double fallback) {
  if (!value.isFinite || value <= 0.0) {
    return fallback;
  }
  return value;
}

Color resolveAetronAccentColor({required bool isDark}) =>
    isDark ? defaultAetronDarkAccent : defaultAetronLightAccent;

Color resolveAetronWordmarkColor({required bool isDark}) =>
    isDark ? KineticColors.dark.textPrimary : KineticColors.light.textPrimary;

class AetronBrandMark extends StatelessWidget {
  final double size;
  final Color? color;
  final bool? forceDark;

  const AetronBrandMark({
    super.key,
    this.size = 44.0,
    this.color,
    this.forceDark,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = _resolveLogoDarkMode(context, forceDark);
    final markColor = color ?? resolveAetronAccentColor(isDark: isDark);
    final safeSize = _positiveOr(size, 44.0);
    final height = safeSize * (aetronMarkHeight / aetronMarkWidth);
    return SizedBox(
      width: safeSize,
      height: safeSize,
      child: Center(
        child: CustomPaint(
          size: Size(safeSize, height),
          painter: AetronBrandMarkPainter(
            strokeProgress: 1.0,
            fillProgress: 1.0,
            color: markColor,
          ),
        ),
      ),
    );
  }
}

class AetronWordmark extends StatelessWidget {
  final double height;
  final double? width;
  final Color? accentColor;
  final Color? color;
  final bool? forceDark;
  final bool showUnderline;
  final String? semanticLabel;

  const AetronWordmark({
    super.key,
    this.height = 20.0,
    this.width,
    this.accentColor,
    this.color,
    this.forceDark,
    this.showUnderline = true,
    this.semanticLabel = 'AETRON',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = _resolveLogoDarkMode(context, forceDark);
    final resolvedAccent =
        accentColor ?? resolveAetronAccentColor(isDark: isDark);
    final resolvedColor = color ?? resolveAetronWordmarkColor(isDark: isDark);
    const aspectRatio = aetronWordmarkWidth / aetronWordmarkHeight;
    final explicitWidth = width;
    final safeHeight = _positiveOr(height, 20.0);
    final resolvedWidth = explicitWidth == null
        ? safeHeight * aspectRatio
        : _positiveOr(explicitWidth, safeHeight * aspectRatio);
    final resolvedHeight = explicitWidth == null
        ? safeHeight
        : resolvedWidth / aspectRatio;

    final paint = SizedBox(
      width: resolvedWidth,
      height: resolvedHeight,
      child: CustomPaint(
        size: Size(resolvedWidth, resolvedHeight),
        painter: AetronWordmarkPainter(
          progress: 1.0,
          accentColor: resolvedAccent,
          color: resolvedColor,
          showUnderline: showUnderline,
        ),
      ),
    );

    final label = semanticLabel;
    if (label == null) {
      return paint;
    }
    return Semantics(label: label, child: paint);
  }
}

class AetronBrandLockup extends StatelessWidget {
  final double markSize;
  final double? wordmarkHeight;
  final double? spacing;
  final Color? accentColor;
  final Color? wordmarkColor;
  final bool? forceDark;
  final bool showUnderline;
  final String? semanticLabel;

  const AetronBrandLockup({
    super.key,
    this.markSize = 28.0,
    this.wordmarkHeight,
    this.spacing,
    this.accentColor,
    this.wordmarkColor,
    this.forceDark,
    this.showUnderline = true,
    this.semanticLabel = 'AETRON',
  });

  @override
  Widget build(BuildContext context) {
    final safeMarkSize = _positiveOr(markSize, 28.0);
    final resolvedWordmarkHeight = wordmarkHeight ?? (safeMarkSize * 0.64);
    final rawSpacing = spacing ?? (safeMarkSize * 0.28);
    final resolvedSpacing = rawSpacing.isFinite && rawSpacing >= 0.0
        ? rawSpacing
        : 0.0;

    final lockup = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AetronBrandMark(
          size: safeMarkSize,
          color: accentColor,
          forceDark: forceDark,
        ),
        SizedBox(width: resolvedSpacing),
        AetronWordmark(
          height: resolvedWordmarkHeight,
          accentColor: accentColor,
          color: wordmarkColor,
          forceDark: forceDark,
          showUnderline: showUnderline,
          semanticLabel: null,
        ),
      ],
    );

    final label = semanticLabel;
    if (label == null) {
      return lockup;
    }
    return Semantics(label: label, child: lockup);
  }
}
