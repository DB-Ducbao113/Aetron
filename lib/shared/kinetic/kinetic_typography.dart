import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_font_resolver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class KineticTypography {
  const KineticTypography._();

  static const String displayFontFamily = KineticFontResolver.bodyFontFamily;
  static const String bodyFontFamily = KineticFontResolver.bodyFontFamily;
  static const String metricFontFamily = KineticFontResolver.metricFontFamily;
  static const String fontFamily = displayFontFamily;

  static const List<FontFeature> tabularFigures =
      KineticFontResolver.tabularFigures;

  static const List<FontVariation> metricBoldVariations = [
    FontVariation('wght', 700),
  ];

  static const List<FontVariation> metricSemiBoldVariations = [
    FontVariation('wght', 600),
  ];

  static String? bodyFontFamilyFor(TargetPlatform platform) =>
      KineticFontResolver.bodyFontFamilyFor(platform);

  static String? metricFontFamilyFor(TargetPlatform platform) =>
      KineticFontResolver.metricFontFamilyFor(platform);

  static FontWeight clampMetricWeight(
    FontWeight weight, {
    TargetPlatform? platform,
  }) => KineticFontResolver.clampMetricWeight(
    weight,
    platform ?? defaultTargetPlatform,
  );

  static List<FontVariation>? metricVariationsFor(
    TargetPlatform platform, {
    FontWeight? weight,
  }) => KineticFontResolver.metricVariationsFor(platform, weight: weight);

  static TextStyle resolveTextStyle(
    TextStyle base,
    TargetPlatform platform, {
    Color? color,
    bool metric = false,
  }) => KineticFontResolver.resolveTextStyle(
    base,
    platform,
    color: color,
    metric: metric,
  );

  static TextStyle tabular(TextStyle base, {TargetPlatform? platform}) =>
      KineticFontResolver.resolveTextStyle(
        base,
        platform ?? defaultTargetPlatform,
        metric: true,
      );

  static TextTheme buildTextTheme(
    KineticColors colors,
    TargetPlatform platform,
  ) => TextTheme(
    displayLarge: resolveTextStyle(
      displayLarge,
      platform,
      color: colors.textPrimary,
    ),
    headlineLarge: resolveTextStyle(
      headlineLarge,
      platform,
      color: colors.textPrimary,
    ),
    headlineMedium: resolveTextStyle(
      headlineMedium,
      platform,
      color: colors.textPrimary,
    ),
    headlineSmall: resolveTextStyle(
      headlineSmall,
      platform,
      color: colors.textPrimary,
    ),
    bodyLarge: resolveTextStyle(bodyLarge, platform, color: colors.textPrimary),
    bodyMedium: resolveTextStyle(
      bodyMedium,
      platform,
      color: colors.textSecondary,
    ),
    bodySmall: resolveTextStyle(bodySmall, platform, color: colors.textMuted),
    labelLarge: resolveTextStyle(label, platform, color: colors.textPrimary),
    labelMedium: resolveTextStyle(unitLabel, platform, color: colors.textMuted),
  );

  static bool get _isAppleNative =>
      KineticFontResolver.useAppleSystemFont(defaultTargetPlatform);

  static TextStyle _metric(
    double fontSize,
    FontWeight weight,
    double letterSpacing,
    double height,
  ) {
    final target = defaultTargetPlatform;
    return TextStyle(
      fontFamily: metricFontFamilyFor(target),
      fontSize: fontSize,
      fontWeight: clampMetricWeight(weight, platform: target),
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: tabularFigures,
      fontVariations: metricVariationsFor(target, weight: weight),
    );
  }

  static TextStyle _text(
    double fontSize,
    FontWeight fontWeight,
    double height, {
    double? letterSpacing,
    List<FontFeature>? fontFeatures,
  }) => TextStyle(
    fontFamily: bodyFontFamilyFor(defaultTargetPlatform),
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    fontFeatures: fontFeatures,
  );

  static TextStyle get metricHero => _metric(52, FontWeight.w800, -1.0, 1.0);
  static TextStyle get metricMega => _metric(56, FontWeight.w800, -1.1, 1.0);
  static TextStyle get metricMedium => _metric(26, FontWeight.w800, -0.2, 1.15);
  static TextStyle get metricSmall => _metric(20, FontWeight.w800, -0.15, 1.2);
  static TextStyle get metricCompact => _metric(24, FontWeight.w800, -0.3, 1.1);
  static TextStyle get metricCard => _metric(22, FontWeight.w800, -0.3, 1.15);
  static TextStyle get metricUnit => _metric(18, FontWeight.w700, 0.15, 1.2);

  static TextStyle get displayXL => _text(
    38,
    FontWeight.w800,
    _isAppleNative ? 1.15 : 1.1,
    letterSpacing: -0.4,
    fontFeatures: tabularFigures,
  );

  static TextStyle get displayLarge => _text(
    32,
    FontWeight.w700,
    1.2,
    letterSpacing: -0.64,
    fontFeatures: tabularFigures,
  );

  static TextStyle get headlineLarge =>
      _text(24, FontWeight.w700, 1.25, letterSpacing: -0.48);

  static TextStyle get headlineMedium =>
      _text(18, FontWeight.w600, 1.3, letterSpacing: -0.18);

  static TextStyle get headlineSmall => _text(16, FontWeight.w600, 1.35);
  static TextStyle get bodyLarge => _text(16, FontWeight.w400, 1.5);
  static TextStyle get bodyMedium => _text(14, FontWeight.w400, 1.45);
  static TextStyle get bodySmall => _text(12, FontWeight.w400, 1.4);

  static TextStyle get unitLabel =>
      _text(11, FontWeight.w700, 1.2, letterSpacing: 0.15);

  static TextStyle get label =>
      _text(13, FontWeight.w600, 1.2, letterSpacing: 0.26);

  static TextStyle get pageTitle => _text(
    24,
    FontWeight.w800,
    _isAppleNative ? 1.24 : 1.2,
    letterSpacing: -0.35,
  );

  static TextStyle get sectionTitle =>
      _text(16, FontWeight.w700, 1.25, letterSpacing: -0.2);

  static TextStyle get tabEyebrow =>
      _text(11, FontWeight.w800, 1.2, letterSpacing: 0.2);

  static TextStyle get tabTitle => _text(
    28,
    FontWeight.w800,
    _isAppleNative ? 1.22 : 1.18,
    letterSpacing: -0.45,
  );

  static TextStyle get cardEyebrow =>
      _text(11, FontWeight.w800, 1.2, letterSpacing: 0.2);

  static TextStyle get segmentedLabel =>
      _text(12, FontWeight.w700, 1.2, letterSpacing: 0.1);

  static TextStyle get pageTitleCompact =>
      _text(20, FontWeight.w800, 1.2, letterSpacing: -0.3);

  static TextStyle get pageEyebrow =>
      _text(11, FontWeight.w700, 1.2, letterSpacing: 0.2);

  static TextStyle get greeting =>
      _text(12, FontWeight.w600, 1.3, letterSpacing: 0.2);

  static TextStyle get displayName =>
      _text(19, FontWeight.w700, 1.2, letterSpacing: -0.3);

  static TextStyle get sectionEyebrow => unitLabel;
  static TextStyle get caption => _text(11, FontWeight.w400, 1.3);

  static TextStyle get cardTitle =>
      _text(20, FontWeight.w700, 1.2, letterSpacing: -0.2);

  static TextStyle tabEyebrowOf(KineticColors colors) =>
      tabEyebrow.copyWith(color: colors.textMuted);

  static TextStyle tabTitleOf(KineticColors colors) =>
      tabTitle.copyWith(color: colors.textPrimary);

  static TextStyle sectionTitleOf(KineticColors colors) =>
      sectionTitle.copyWith(color: colors.textPrimary);

  static TextStyle cardEyebrowOf(KineticColors colors, {Color? color}) =>
      cardEyebrow.copyWith(color: color ?? colors.primary);

  static TextStyle linkActionOf(KineticColors colors) => label.copyWith(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    color: colors.primary,
  );
}
