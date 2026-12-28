import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_gradients.dart';
import 'package:flutter/material.dart';

enum KineticButtonVariant { primary, secondary, tinted, ghost, danger }

@immutable
class KineticButtonStyleSpec {
  const KineticButtonStyleSpec({
    required this.bgColor,
    required this.fgColor,
    this.border,
    this.shadows,
    this.gradient,
  });

  final Color bgColor;
  final Color fgColor;
  final BorderSide? border;
  final List<BoxShadow>? shadows;
  final Gradient? gradient;

  static Color destructiveInk(KineticColors colors) => colors.dangerText;

  static Color destructiveTintFill(KineticColors colors) =>
      colors.destructiveFill.withValues(alpha: colors.isDark ? 0.22 : 0.12);

  static KineticButtonStyleSpec resolve({
    required KineticButtonVariant variant,
    required KineticColors colors,
    required bool isDisabled,
    required bool isIOS,
    required bool canBlur,
    bool insideGlass = false,
    required bool highContrast,
    Color? primaryBackgroundColor,
  }) => switch (variant) {
    KineticButtonVariant.primary => _primary(
      colors,
      isDisabled: isDisabled,
      isIOS: isIOS,
      canBlur: canBlur,
      insideGlass: insideGlass,
      highContrast: highContrast,
      primaryBackgroundColor: primaryBackgroundColor,
    ),
    KineticButtonVariant.secondary => _secondary(
      colors,
      isDisabled: isDisabled,
      canBlur: canBlur,
      insideGlass: insideGlass,
      highContrast: highContrast,
    ),
    KineticButtonVariant.tinted => _tinted(
      colors,
      isDisabled: isDisabled,
      highContrast: highContrast,
    ),
    KineticButtonVariant.ghost => KineticButtonStyleSpec(
      bgColor: Colors.transparent,
      fgColor: isDisabled ? colors.textMuted : colors.textSecondary,
    ),
    KineticButtonVariant.danger => _danger(
      colors,
      isDisabled: isDisabled,
      canBlur: canBlur,
      insideGlass: insideGlass,
      highContrast: highContrast,
    ),
  };

  static KineticButtonStyleSpec _primary(
    KineticColors colors, {
    required bool isDisabled,
    required bool isIOS,
    required bool canBlur,
    required bool insideGlass,
    required bool highContrast,
    Color? primaryBackgroundColor,
  }) {
    if (isDisabled) {
      return KineticButtonStyleSpec(
        bgColor: colors.surface3,
        fgColor: colors.textMuted,
      );
    }
    final isDark = colors.isDark;
    final resolvedFill = primaryBackgroundColor ?? colors.accentFill;
    final side = highContrast
        ? BorderSide(color: colors.borderControl, width: 1.5)
        : null;
    final shadows = highContrast || isIOS || insideGlass
        ? null
        : [
            BoxShadow(
              color: isDark
                  ? const Color(0x3D041F4F)
                  : resolvedFill.withValues(alpha: 0.20),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ];
    return KineticButtonStyleSpec(
      bgColor: resolvedFill,
      fgColor: Colors.white,
      gradient: primaryBackgroundColor == null
          ? KineticGradients.primaryButton(colors, translucent: canBlur)
          : null,
      border: side,
      shadows: shadows,
    );
  }

  static KineticButtonStyleSpec _secondary(
    KineticColors colors, {
    required bool isDisabled,
    required bool canBlur,
    required bool insideGlass,
    required bool highContrast,
  }) {
    final isDark = colors.isDark;
    final gradient = canBlur ? _secondaryGlassGradient(isDark) : null;
    final Color bgColor;
    if (isDisabled) {
      bgColor = colors.surface2;
    } else if (highContrast) {
      bgColor = colors.surface1;
    } else if (insideGlass) {
      bgColor = isDark
          ? Colors.white.withValues(alpha: 0.10)
          : Colors.white.withValues(alpha: 0.28);
    } else if (!canBlur) {
      bgColor = isDark ? const Color(0x2E787880) : const Color(0x14787880);
    } else {
      bgColor = isDark ? const Color(0x1F3B587A) : const Color(0x12787880);
    }
    final borderColor = _secondaryBorderColor(
      colors,
      isDark: isDark,
      canBlur: canBlur,
      insideGlass: insideGlass,
      highContrast: highContrast,
    );
    return KineticButtonStyleSpec(
      bgColor: bgColor,
      fgColor: isDisabled ? colors.textMuted : colors.textPrimary,
      gradient: gradient,
      border: BorderSide(color: borderColor, width: highContrast ? 1.5 : 0.75),
    );
  }

  static KineticButtonStyleSpec _tinted(
    KineticColors colors, {
    required bool isDisabled,
    required bool highContrast,
  }) {
    if (isDisabled) {
      return KineticButtonStyleSpec(
        bgColor: colors.surface2,
        fgColor: colors.textMuted,
      );
    }
    return KineticButtonStyleSpec(
      bgColor: colors.primary.withValues(alpha: colors.isDark ? 0.20 : 0.11),
      fgColor: colors.primary,
      border: highContrast
          ? BorderSide(color: colors.primary, width: 1.5)
          : BorderSide(
              color: colors.primary.withValues(
                alpha: colors.isDark ? 0.28 : 0.18,
              ),
              width: 0.5,
            ),
    );
  }

  static LinearGradient _secondaryGlassGradient(bool isDark) {
    if (isDark) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x333A3A40), Color(0x262C2C32)],
      );
    }
    return const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0x52FFFFFF), Color(0x3CF2F6FC)],
    );
  }

  static Color _secondaryBorderColor(
    KineticColors colors, {
    required bool isDark,
    required bool canBlur,
    required bool insideGlass,
    required bool highContrast,
  }) {
    if (highContrast) {
      return colors.borderControl;
    }
    if (insideGlass) {
      return isDark
          ? Colors.white.withValues(alpha: 0.18)
          : const Color.fromRGBO(60, 60, 67, 0.15);
    }
    return isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color.fromRGBO(60, 60, 67, 0.14);
  }

  static KineticButtonStyleSpec _danger(
    KineticColors colors, {
    required bool isDisabled,
    required bool canBlur,
    required bool insideGlass,
    required bool highContrast,
  }) {
    if (isDisabled) {
      return KineticButtonStyleSpec(
        bgColor: colors.surface1,
        fgColor: colors.textMuted,
        border: BorderSide(color: colors.borderSubtle, width: 1.0),
      );
    }
    final tinted = destructiveTintFill(colors);
    final bgColor = (canBlur || insideGlass)
        ? tinted
        : Color.alphaBlend(tinted, colors.surface1);
    final fgColor = destructiveInk(colors);
    final borderColor = highContrast
        ? colors.dangerText
        : colors.dangerText.withValues(alpha: 0.65);
    return KineticButtonStyleSpec(
      bgColor: bgColor,
      fgColor: fgColor,
      border: BorderSide(color: borderColor, width: highContrast ? 1.5 : 1.0),
    );
  }
}
