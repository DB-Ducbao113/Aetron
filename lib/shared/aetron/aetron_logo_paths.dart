import 'dart:ui';

import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_cache.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_geometry.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_painters.dart';
import 'package:fitness_exercise_application/shared/aetron/logo/aetron_logo_widgets.dart';

export 'logo/aetron_logo_painters.dart' show AetronBrandMarkPainter;
export 'logo/aetron_wordmark_painter.dart' show AetronWordmarkPainter;
export 'logo/aetron_logo_widgets.dart'
    show AetronBrandLockup, AetronBrandMark, AetronWordmark;

class AetronLogoPaths {
  const AetronLogoPaths._();

  static const Color darkAccentColor = defaultAetronDarkAccent;
  static const Color lightAccentColor = defaultAetronLightAccent;
  static const Color darkWordmarkColor = Color(0xFFF5F5F7);
  static const Color lightWordmarkColor = Color(0xFF1C1C1E);
  static const Color darkTipColor = Color(0xFFFFFFFF);
  static const Color lightTipColor = Color(0xFFFFFFFF);

  static const double markMinX = aetronMarkMinX;
  static const double markMinY = aetronMarkMinY;
  static const double markWidth = aetronMarkWidth;
  static const double markHeight = aetronMarkHeight;
  static const double markAspectRatio = markWidth / markHeight;

  static const double wordmarkWidth = aetronWordmarkWidth;
  static const double wordmarkHeight = aetronWordmarkHeight;
  static const double wordmarkAspectRatio = wordmarkWidth / wordmarkHeight;

  static Color accentColorFor({required bool isDark}) =>
      resolveAetronAccentColor(isDark: isDark);

  static Color wordmarkColorFor({required bool isDark}) =>
      resolveAetronWordmarkColor(isDark: isDark);

  static Path buildPrimaryWingPath(Size size) =>
      Path.from(AetronLogoCache.markFor(size).primary);

  static Path buildSecondaryWingPath(Size size) =>
      Path.from(AetronLogoCache.markFor(size).secondary);

  static Path buildMarkPath(Size size) =>
      Path.from(AetronLogoCache.markFor(size).combined);

  static List<Path> buildWordmarkGlyphPaths(Size size) =>
      AetronLogoCache.wordmarkFor(
        size,
      ).glyphs.map(Path.from).toList(growable: false);
}
