import 'package:flutter/material.dart';

export 'kinetic_semantic_colors.dart';

@immutable
class KineticColors extends ThemeExtension<KineticColors> {
  final Color background;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color primary;
  final Color onPrimary;
  final Color secondary;
  final Color tertiary;
  final Color error;
  final Color onError;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color textMutedOnGlass;
  final Color borderSubtle;
  final Color borderAccent;
  final Color borderStrong;
  final Color borderControl;
  final Color accentFill;
  final Color glow;
  final Color successText;
  final Color tertiaryText;
  final Color dangerText;
  final Color destructiveFill;
  final bool highContrast;

  const KineticColors({
    required this.background,
    required this.surface1,
    required this.surface2,
    required this.surface3,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.tertiary,
    required this.error,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.borderSubtle,
    required this.borderAccent,
    required this.borderStrong,
    required this.accentFill,
    required this.glow,
    this.onError = const Color(0xFFFFFFFF),
    this.textMutedOnGlass = const Color(0xFF4A596B),
    this.borderControl = const Color(0xFF7B8B9E),
    this.successText = const Color(0xFF166534),
    this.tertiaryText = const Color(0xFF92400E),
    this.dangerText = const Color(0xFFB91C1C),
    this.destructiveFill = const Color(0xFFB91C1C),
    this.highContrast = false,
  });

  static const dark = KineticColors(
    background: Color(0xFF000000),
    surface1: Color(0xFF1C1C1E),
    surface2: Color(0xFF2C2C2E),
    surface3: Color(0xFF3A3A3C),
    primary: Color(0xFF64B5FF),
    onPrimary: Color(0xFF041120),
    secondary: Color(0xFF5AC8FA),
    tertiary: Color(0xFFFFD60A),
    error: Color(0xFFFF453A),
    onError: Color(0xFF1F0909),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xB8EBEBF5),
    textMuted: Color(0x99EBEBF5),
    textMutedOnGlass: Color(0xC7EBEBF5),
    borderSubtle: Color(0x1AFFFFFF),
    borderAccent: Color(0x4D0A84FF),
    borderStrong: Color(0x2EFFFFFF),
    borderControl: Color(0xFF636366),
    accentFill: Color(0xFF1A6AC4),
    glow: Color(0x380A84FF),
    successText: Color(0xFF30D158),
    tertiaryText: Color(0xFFFFD60A),
    dangerText: Color(0xFFFF6961),
    destructiveFill: Color(0xFFB91C1C),
  );

  static const light = KineticColors(
    background: Color(0xFFF2F2F7),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFE9ECF2),
    surface3: Color(0xFFDCE1EA),
    primary: Color(0xFF0066CC),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF34AADC),
    tertiary: Color(0xFFFF9500),
    error: Color(0xFFDC2626),
    onError: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF1C1C1E),
    textSecondary: Color(0xFF48484A),
    textMuted: Color(0xFF636366),
    textMutedOnGlass: Color(0xFF3A3A3C),
    borderSubtle: Color(0x1F3C3C43),
    borderAccent: Color(0x33007AFF),
    borderStrong: Color(0x2E3C3C43),
    borderControl: Color(0xFF7B8B9E),
    accentFill: Color(0xFF0066CC),
    glow: Color(0x26007AFF),
    successText: Color(0xFF1B7F37),
    tertiaryText: Color(0xFF9A5000),
    dangerText: Color(0xFFC62828),
    destructiveFill: Color(0xFFD92D20),
  );

  static const darkHighContrast = KineticColors(
    background: Color(0xFF060B12),
    surface1: Color(0xFF13202E),
    surface2: Color(0xFF1D2F42),
    surface3: Color(0xFF2A4056),
    primary: Color(0xFFB8D6FF),
    onPrimary: Color(0xFF040C18),
    secondary: Color(0xFF93C5FD),
    tertiary: Color(0xFFF6DB9E),
    error: Color(0xFFFECACA),
    onError: Color(0xFF140404),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFDCE6F2),
    textMuted: Color(0xFFC9D6E5),
    textMutedOnGlass: Color(0xFFDCE6F2),
    borderSubtle: Color(0xFF6B8299),
    borderAccent: Color(0x80B8D6FF),
    borderStrong: Color(0xFF9FB0C5),
    borderControl: Color(0xFF9FB0C5),
    accentFill: Color(0xFF1E5AA8),
    glow: Color(0x4DB8D6FF),
    successText: Color(0xFF86EFAC),
    tertiaryText: Color(0xFFF6DB9E),
    dangerText: Color(0xFFFECACA),
    destructiveFill: Color(0xFF991B1B),
    highContrast: true,
  );

  static const lightHighContrast = KineticColors(
    background: Color(0xFFF4F7FB),
    surface1: Color(0xFFFFFFFF),
    surface2: Color(0xFFE3EBF5),
    surface3: Color(0xFFD2DDEA),
    primary: Color(0xFF093E8A),
    onPrimary: Color(0xFFFFFFFF),
    secondary: Color(0xFF1E3A8A),
    tertiary: Color(0xFFD97706),
    error: Color(0xFF991B1B),
    onError: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0B1524),
    textSecondary: Color(0xFF2C3B4D),
    textMuted: Color(0xFF374657),
    textMutedOnGlass: Color(0xFF2C3B4D),
    borderSubtle: Color(0xFF556476),
    borderAccent: Color(0x66093E8A),
    borderStrong: Color(0xFF475769),
    borderControl: Color(0xFF475769),
    accentFill: Color(0xFF093E8A),
    glow: Color(0x33093E8A),
    successText: Color(0xFF14532D),
    tertiaryText: Color(0xFF78350F),
    dangerText: Color(0xFF991B1B),
    destructiveFill: Color(0xFF991B1B),
    highContrast: true,
  );

  bool get isDark => background.computeLuminance() < 0.2;

  Color get primaryTint =>
      isDark ? const Color(0xFF16283E) : const Color(0xFFEAF3FF);

  Color get success =>
      isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A);

  Color get successTint =>
      isDark ? const Color(0xFF102A1A) : const Color(0xFFDCFCE7);

  @override
  KineticColors copyWith({
    Color? background,
    Color? surface1,
    Color? surface2,
    Color? surface3,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? tertiary,
    Color? error,
    Color? onError,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? textMutedOnGlass,
    Color? borderSubtle,
    Color? borderAccent,
    Color? borderStrong,
    Color? borderControl,
    Color? accentFill,
    Color? glow,
    Color? successText,
    Color? tertiaryText,
    Color? dangerText,
    Color? destructiveFill,
    bool? highContrast,
  }) {
    return KineticColors(
      background: background ?? this.background,
      surface1: surface1 ?? this.surface1,
      surface2: surface2 ?? this.surface2,
      surface3: surface3 ?? this.surface3,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      tertiary: tertiary ?? this.tertiary,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      textMutedOnGlass: textMutedOnGlass ?? this.textMutedOnGlass,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      borderAccent: borderAccent ?? this.borderAccent,
      borderStrong: borderStrong ?? this.borderStrong,
      borderControl: borderControl ?? this.borderControl,
      accentFill: accentFill ?? this.accentFill,
      glow: glow ?? this.glow,
      successText: successText ?? this.successText,
      tertiaryText: tertiaryText ?? this.tertiaryText,
      dangerText: dangerText ?? this.dangerText,
      destructiveFill: destructiveFill ?? this.destructiveFill,
      highContrast: highContrast ?? this.highContrast,
    );
  }

  @override
  KineticColors lerp(ThemeExtension<KineticColors>? other, double t) {
    if (other is! KineticColors) {
      return this;
    }
    return KineticColors(
      background: Color.lerp(background, other.background, t)!,
      surface1: Color.lerp(surface1, other.surface1, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      surface3: Color.lerp(surface3, other.surface3, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      textMutedOnGlass: Color.lerp(
        textMutedOnGlass,
        other.textMutedOnGlass,
        t,
      )!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderAccent: Color.lerp(borderAccent, other.borderAccent, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      borderControl: Color.lerp(borderControl, other.borderControl, t)!,
      accentFill: Color.lerp(accentFill, other.accentFill, t)!,
      glow: Color.lerp(glow, other.glow, t)!,
      successText: Color.lerp(successText, other.successText, t)!,
      tertiaryText: Color.lerp(tertiaryText, other.tertiaryText, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      destructiveFill: Color.lerp(destructiveFill, other.destructiveFill, t)!,
      highContrast: t < 0.5 ? highContrast : other.highContrast,
    );
  }
}

extension KineticThemeContext on BuildContext {
  KineticColors get kinetic {
    final theme = Theme.of(this);
    final ext = theme.extension<KineticColors>();
    if (ext != null) {
      return ext;
    }
    final isDark = theme.brightness == Brightness.dark;
    final highContrast = MediaQuery.maybeHighContrastOf(this) ?? false;
    if (highContrast) {
      return isDark
          ? KineticColors.darkHighContrast
          : KineticColors.lightHighContrast;
    }
    return isDark ? KineticColors.dark : KineticColors.light;
  }
}
