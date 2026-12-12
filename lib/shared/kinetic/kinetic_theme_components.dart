import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_surface_finish.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/material.dart';

class KineticThemeMetrics {
  final TargetPlatform platform;
  final bool ios;
  final bool isDark;
  final bool highContrast;
  final double controlWidth;
  final Size buttonMinSize;
  final EdgeInsets buttonPadding;
  final double? buttonFontSize;
  final double? buttonLetterSpacing;

  const KineticThemeMetrics({
    required this.platform,
    required this.ios,
    required this.isDark,
    required this.highContrast,
    required this.controlWidth,
    required this.buttonMinSize,
    required this.buttonPadding,
    required this.buttonFontSize,
    required this.buttonLetterSpacing,
  });

  factory KineticThemeMetrics.resolve({
    required Brightness brightness,
    required TargetPlatform platform,
    required bool highContrast,
  }) {
    final ios = platform == TargetPlatform.iOS;
    return KineticThemeMetrics(
      platform: platform,
      ios: ios,
      isDark: brightness == Brightness.dark,
      highContrast: highContrast,
      controlWidth: highContrast ? 1.5 : 1.0,
      buttonMinSize: ios
          ? const Size(KineticTokens.minTouchTarget, KineticTokens.buttonHeight)
          : const Size(48, 48),
      buttonPadding: ios
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
          : const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      buttonFontSize: ios ? 12.5 : null,
      buttonLetterSpacing: ios ? 0 : null,
    );
  }

  TextStyle buttonLabelStyle({FontWeight? fontWeight}) =>
      KineticTypography.resolveTextStyle(
        KineticTypography.label,
        platform,
      ).copyWith(
        fontSize: buttonFontSize,
        fontWeight: fontWeight,
        letterSpacing: buttonLetterSpacing,
      );
}

OutlineInputBorder _inputBorder(Color color, double width) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
      borderSide: BorderSide(color: color, width: width),
    );

Color _cardBorderColor(KineticColors colors, KineticThemeMetrics m) {
  if (m.highContrast) {
    return colors.borderControl;
  }
  return m.isDark ? colors.borderStrong : colors.borderSubtle;
}

IconButtonThemeData? buildKineticIconButtonTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) {
  if (!m.ios) {
    return null;
  }
  return IconButtonThemeData(
    style: IconButton.styleFrom(
      foregroundColor: colors.textPrimary,
      backgroundColor: Colors.transparent,
      minimumSize: const Size(
        KineticTokens.minTouchTarget,
        KineticTokens.minTouchTarget,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: EdgeInsets.zero,
      shape: const CircleBorder(),
      highlightColor: colors.primary.withValues(alpha: 0.12),
    ),
  );
}

CardThemeData buildKineticCardTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) => CardThemeData(
  color: colors.surface1,
  elevation: 0,
  shape: KineticTokens.squircleBorder(
    KineticTokens.radiusCard,
    side: BorderSide(
      color: _cardBorderColor(colors, m),
      width: m.highContrast ? 1.5 : 0.5,
    ),
  ),
);

Widget _iosButtonMaterialLayer(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => KineticSurfaceFinish.materialLayer(context, states, child, emphasis: true);

ElevatedButtonThemeData buildKineticElevatedButtonTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) {
  final useFinish = m.ios && !m.highContrast;
  final baseStyle = ElevatedButton.styleFrom(
    backgroundColor: colors.accentFill,
    foregroundColor: Colors.white,
    minimumSize: m.buttonMinSize,
    padding: m.buttonPadding,
    shape: const StadiumBorder(),
    textStyle: m.buttonLabelStyle(
      fontWeight: m.ios ? FontWeight.w600 : FontWeight.w700,
    ),
    elevation: 0,
  );
  return ElevatedButtonThemeData(
    style: useFinish
        ? baseStyle.copyWith(backgroundBuilder: _iosButtonMaterialLayer)
        : baseStyle,
  );
}

OutlinedButtonThemeData buildKineticOutlinedButtonTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) => OutlinedButtonThemeData(
  style: OutlinedButton.styleFrom(
    foregroundColor: colors.textPrimary,
    backgroundColor: m.highContrast
        ? colors.surface1
        : (m.isDark ? const Color(0x2E787880) : const Color(0x14787880)),
    minimumSize: m.buttonMinSize,
    padding: m.buttonPadding,
    side: m.highContrast
        ? BorderSide(color: colors.borderControl, width: 1.5)
        : BorderSide(color: colors.borderSubtle, width: 0.5),
    shape: const StadiumBorder(),
    textStyle: m.buttonLabelStyle(fontWeight: FontWeight.w600),
  ),
);

TextButtonThemeData buildKineticTextButtonTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) => TextButtonThemeData(
  style: TextButton.styleFrom(
    foregroundColor: colors.primary,
    minimumSize: m.buttonMinSize,
    padding: EdgeInsets.symmetric(horizontal: m.ios ? 10 : 16),
    textStyle: m.buttonLabelStyle(fontWeight: m.ios ? FontWeight.w600 : null),
  ),
);

InputDecorationTheme buildKineticInputDecorationTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) {
  final restFill = m.highContrast
      ? colors.surface1
      : (m.isDark ? const Color(0x33787880) : const Color(0x14787880));
  final restBorder = m.highContrast
      ? _inputBorder(colors.borderControl, 1.5)
      : OutlineInputBorder(
          borderRadius: BorderRadius.circular(KineticTokens.radiusMD),
          borderSide: BorderSide.none,
        );
  return InputDecorationTheme(
    filled: true,
    fillColor: restFill,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 16,
      vertical: m.ios ? 12 : 14,
    ),
    hintStyle: KineticTypography.resolveTextStyle(
      KineticTypography.bodyMedium,
      m.platform,
      color: colors.textMuted,
    ),
    labelStyle: KineticTypography.resolveTextStyle(
      KineticTypography.bodyMedium,
      m.platform,
      color: colors.textSecondary,
    ),
    border: restBorder,
    enabledBorder: restBorder,
    focusedBorder: _inputBorder(colors.accentFill, 1.5),
    errorBorder: _inputBorder(colors.error, 1.2),
    focusedErrorBorder: _inputBorder(colors.error, 1.5),
  );
}

DialogThemeData buildKineticDialogTheme(
  KineticColors colors,
  KineticThemeMetrics m,
) => DialogThemeData(
  backgroundColor: colors.surface1,
  elevation: m.ios ? 0 : 16,
  shape: KineticTokens.squircleBorder(
    KineticTokens.radiusHero,
    side: BorderSide(
      color: m.highContrast ? colors.borderControl : colors.borderSubtle,
      width: m.highContrast ? 1.5 : 0.5,
    ),
  ),
  titleTextStyle: KineticTypography.resolveTextStyle(
    KineticTypography.headlineMedium,
    m.platform,
    color: colors.textPrimary,
  ),
  contentTextStyle: KineticTypography.resolveTextStyle(
    KineticTypography.bodyMedium,
    m.platform,
    color: colors.textSecondary,
  ),
);
