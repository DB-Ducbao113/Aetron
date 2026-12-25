import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class KineticFontResolver {
  const KineticFontResolver._();

  static const String bodyFontFamily = 'BeVietnamPro';
  static const String metricFontFamily = 'SpaceGrotesk';

  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static bool useAppleSystemFont(TargetPlatform platform) =>
      !kIsWeb && platform == TargetPlatform.iOS;

  static String? bodyFontFamilyFor(TargetPlatform platform) =>
      useAppleSystemFont(platform) ? null : bodyFontFamily;

  static String? metricFontFamilyFor(TargetPlatform platform) =>
      useAppleSystemFont(platform) ? null : metricFontFamily;

  static FontWeight clampMetricWeight(
    FontWeight weight,
    TargetPlatform platform,
  ) {
    if (useAppleSystemFont(platform)) {
      return weight;
    }
    if (weight.value > FontWeight.w700.value) {
      return FontWeight.w700;
    }
    if (weight.value < FontWeight.w300.value) {
      return FontWeight.w300;
    }
    return weight;
  }

  static List<FontVariation>? metricVariationsFor(
    TargetPlatform platform, {
    FontWeight? weight,
  }) {
    if (useAppleSystemFont(platform)) {
      return null;
    }
    final clamped = (weight?.value ?? 700).clamp(300, 700).toDouble();
    return [FontVariation('wght', clamped)];
  }

  static List<FontFeature> mergeTabularFeatures(List<FontFeature>? existing) {
    if (existing == null || existing.isEmpty) {
      return tabularFigures;
    }
    if (existing.any((feature) => feature.feature == 'tnum')) {
      return existing;
    }
    return [...existing, ...tabularFigures];
  }

  static TextStyle resolveTextStyle(
    TextStyle base,
    TargetPlatform platform, {
    Color? color,
    bool metric = false,
  }) {
    final String? family;
    final FontWeight? weight;
    final List<FontFeature>? features;
    final List<FontVariation>? variations;
    if (metric) {
      family = metricFontFamilyFor(platform);
      weight = base.fontWeight == null
          ? null
          : clampMetricWeight(base.fontWeight!, platform);
      features = mergeTabularFeatures(base.fontFeatures);
      variations = metricVariationsFor(
        platform,
        weight: base.fontWeight ?? FontWeight.w400,
      );
    } else {
      family = bodyFontFamilyFor(platform);
      weight = base.fontWeight;
      features = base.fontFeatures;
      variations = base.fontVariations;
    }
    return TextStyle(
      inherit: base.inherit,
      color: base.foreground == null ? (color ?? base.color) : null,
      backgroundColor: base.background == null ? base.backgroundColor : null,
      fontSize: base.fontSize,
      fontWeight: weight,
      fontStyle: base.fontStyle,
      letterSpacing: base.letterSpacing,
      wordSpacing: base.wordSpacing,
      textBaseline: base.textBaseline,
      height: base.height,
      leadingDistribution: base.leadingDistribution,
      locale: base.locale,
      foreground: base.foreground,
      background: base.background,
      shadows: base.shadows,
      fontFeatures: features,
      fontVariations: variations,
      decoration: base.decoration,
      decorationColor: base.decorationColor,
      decorationStyle: base.decorationStyle,
      decorationThickness: base.decorationThickness,
      debugLabel: base.debugLabel,
      fontFamily: family,
      fontFamilyFallback: base.fontFamilyFallback,
      overflow: base.overflow,
    );
  }
}
