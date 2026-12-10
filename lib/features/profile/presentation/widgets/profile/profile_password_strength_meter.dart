import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class ProfilePasswordStrengthMeter extends StatelessWidget {
  const ProfilePasswordStrengthMeter({
    super.key,
    required this.password,
    required this.lang,
    this.username,
  });

  final String password;
  final AppLanguage lang;
  final String? username;

  int _computeEffectiveScore(
    PasswordSecurityResult result,
    bool hasUsernameRule,
    int maxScore,
  ) {
    var count = 0;
    if (result.isMinLength) count++;
    if (result.hasUppercase) count++;
    if (result.hasLowercase) count++;
    if (result.hasNumber) count++;
    if (result.hasSpecialChar) count++;
    if (hasUsernameRule && result.notContainsUsername) count++;
    if (!result.isValid && count >= maxScore) {
      return maxScore - 1;
    }
    return count;
  }

  (Color, String) _resolveStrength(
    KineticColors colors, {
    required bool isValid,
    required int score,
    required bool hasUsernameRule,
  }) {
    final isVi = lang == AppLanguage.vi;
    if (isValid) {
      return (colors.successText, isVi ? 'Mạnh' : 'Strong');
    }
    final weakCeiling = hasUsernameRule ? 3 : 2;
    if (score <= weakCeiling) {
      return (colors.dangerText, isVi ? 'Yếu' : 'Weak');
    }
    return (colors.tertiaryText, isVi ? 'Trung bình' : 'Medium');
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final isVi = lang == AppLanguage.vi;
    final result = evaluatePasswordSecurity(password, username: username);
    final hasUsernameRule = username != null && username!.trim().length >= 3;
    final maxScore = hasUsernameRule ? 6 : 5;
    final effectiveScore = _computeEffectiveScore(
      result,
      hasUsernameRule,
      maxScore,
    );
    final (strengthColor, strengthLabel) = _resolveStrength(
      colors,
      isValid: result.isValid,
      score: effectiveScore,
      hasUsernameRule: hasUsernameRule,
    );
    final rules = <(String, bool)>[
      (isVi ? 'Tối thiểu 8 ký tự' : '8+ characters', result.isMinLength),
      (isVi ? 'Chữ hoa A–Z' : 'Uppercase A–Z', result.hasUppercase),
      (isVi ? 'Chữ thường a–z' : 'Lowercase a–z', result.hasLowercase),
      (isVi ? 'Chữ số 0–9' : 'Number 0–9', result.hasNumber),
      (isVi ? 'Ký tự đặc biệt' : 'Special symbol', result.hasSpecialChar),
      if (hasUsernameRule)
        (
          AppTranslations.get('no_username_rule', lang),
          result.notContainsUsername,
        ),
    ];

    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: ShapeDecoration(
        color: colors.glassInnerSurface(context, subtle: true),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: BorderSide(
            color: highContrast
                ? colors.borderControl
                : colors.glassInnerBorder(context),
            width: highContrast ? 1.2 : 0.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: KineticProgressTrack(
                  progress: effectiveScore / maxScore,
                  height: 6,
                  fillColor: strengthColor,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                strengthLabel,
                style: KineticTypography.caption.copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (label, met) in rules)
                _PasswordRulePill(label: label, isMet: met),
            ],
          ),
        ],
      ),
    );
  }
}

class _PasswordRulePill extends StatelessWidget {
  const _PasswordRulePill({required this.label, required this.isMet});

  final String label;
  final bool isMet;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final duration = NativeLiquidGlass.reduceMotionOf(context)
        ? Duration.zero
        : KineticTokens.animFast;
    final accent = isMet ? colors.successText : colors.textMuted;

    return AnimatedContainer(
      duration: duration,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isMet
            ? colors.glassInnerTint(
                context,
                colors.successText,
                opaqueFallback: colors.successText.withValues(
                  alpha: colors.isDark ? 0.18 : 0.12,
                ),
              )
            : colors.glassInnerSurface(context, subtle: true),
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        border: Border.all(
          color: highContrast
              ? colors.borderControl
              : colors.glassInnerBorder(context),
          width: highContrast ? 1.2 : 0.5,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BladeIcon(BladeIconName.check, size: 12, color: accent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: KineticTypography.caption.copyWith(
                fontSize: 11,
                fontWeight: isMet ? FontWeight.w700 : FontWeight.w500,
                color: isMet ? colors.textPrimary : colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
