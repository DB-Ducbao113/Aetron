import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_page_transitions.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme_components.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

export 'kinetic_entrance.dart';
export 'kinetic_page_transitions.dart';
export 'kinetic_skeleton.dart';
export 'kinetic_tokens.dart';

class KineticTheme {
  const KineticTheme._();

  static ThemeData get darkTheme => buildTheme(Brightness.dark);
  static ThemeData get lightTheme => buildTheme(Brightness.light);
  static ThemeData get highContrastDarkTheme =>
      buildTheme(Brightness.dark, highContrast: true);
  static ThemeData get highContrastLightTheme =>
      buildTheme(Brightness.light, highContrast: true);

  static KineticColors _colorsFor(Brightness brightness, bool highContrast) {
    final isDark = brightness == Brightness.dark;
    if (highContrast) {
      return isDark
          ? KineticColors.darkHighContrast
          : KineticColors.lightHighContrast;
    }
    return isDark ? KineticColors.dark : KineticColors.light;
  }

  static ColorScheme _colorScheme(
    Brightness brightness,
    KineticColors colors,
    bool isDark,
  ) => ColorScheme(
    brightness: brightness,
    primary: colors.primary,
    onPrimary: colors.onPrimary,
    secondary: colors.secondary,
    onSecondary: colors.onPrimary,
    tertiary: colors.tertiary,
    onTertiary: isDark ? const Color(0xFF1A1204) : colors.textPrimary,
    error: colors.error,
    onError: colors.onError,
    surface: colors.surface1,
    onSurface: colors.textPrimary,
  );

  static ThemeData buildTheme(
    Brightness brightness, {
    TargetPlatform? platform,
    bool highContrast = false,
  }) {
    final target = platform ?? defaultTargetPlatform;
    final colors = _colorsFor(brightness, highContrast);
    final metrics = KineticThemeMetrics.resolve(
      brightness: brightness,
      platform: target,
      highContrast: highContrast,
    );

    return ThemeData(
      useMaterial3: true,
      platform: target,
      splashFactory: metrics.ios ? NoSplash.splashFactory : null,
      cupertinoOverrideTheme: CupertinoThemeData(
        brightness: brightness,
        primaryColor: colors.primary,
        primaryContrastingColor: colors.onPrimary,
        scaffoldBackgroundColor: colors.background,
        barBackgroundColor: colors.surface1,
      ),
      iconButtonTheme: buildKineticIconButtonTheme(colors, metrics),
      brightness: brightness,
      scaffoldBackgroundColor: colors.background,
      fontFamily: KineticTypography.bodyFontFamilyFor(target),
      extensions: [colors],
      colorScheme: _colorScheme(brightness, colors, metrics.isDark),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: KineticTypography.resolveTextStyle(
          KineticTypography.headlineMedium,
          target,
          color: colors.textPrimary,
        ),
      ),
      cardTheme: buildKineticCardTheme(colors, metrics),
      elevatedButtonTheme: buildKineticElevatedButtonTheme(colors, metrics),
      outlinedButtonTheme: buildKineticOutlinedButtonTheme(colors, metrics),
      textButtonTheme: buildKineticTextButtonTheme(colors, metrics),
      inputDecorationTheme: buildKineticInputDecorationTheme(colors, metrics),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface1,
        modalBackgroundColor: colors.surface1,
        elevation: metrics.ios ? 0 : 12,
        shape: const RoundedSuperellipseBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(KineticTokens.radiusHero),
          ),
        ),
      ),
      dialogTheme: buildKineticDialogTheme(colors, metrics),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: highContrast ? 1.0 : 0.5,
        space: 1,
      ),
      pageTransitionsTheme: kineticPageTransitionsTheme,
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surface3,
        contentTextStyle: KineticTypography.resolveTextStyle(
          KineticTypography.bodyMedium,
          target,
          color: colors.textPrimary,
        ),
        actionTextColor: colors.primary,
        behavior: SnackBarBehavior.floating,
        shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
        elevation: 8,
      ),
      textTheme: KineticTypography.buildTextTheme(colors, target),
    );
  }
}
