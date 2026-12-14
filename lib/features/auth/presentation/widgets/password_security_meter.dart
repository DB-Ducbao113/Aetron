import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart'
    show PasswordSecurityResult, evaluatePasswordSecurity;
import 'package:fitness_exercise_application/features/auth/presentation/widgets/password_rule_pill.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_form_copy.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/widgets.dart';

class PasswordSecurityMeter extends StatelessWidget {
  const PasswordSecurityMeter({
    super.key,
    required this.password,
    required this.lang,
    this.username,
    this.compact = false,
  });

  final String password;
  final AppLanguage lang;
  final String? username;
  final bool compact;

  (Color color, String label) _resolveStrength({
    required KineticColors colors,
    required int displayScore,
    required int maxScore,
    required bool hasUsernameRule,
    required bool isValid,
    required bool isVi,
  }) {
    final weakThreshold = hasUsernameRule ? 3 : 2;
    if (displayScore <= weakThreshold) {
      return (colors.dangerText, isVi ? 'Yếu' : 'Weak');
    }
    if (!isValid || displayScore != maxScore) {
      return (colors.tertiaryText, isVi ? 'Trung bình' : 'Medium');
    }
    return (colors.successText, isVi ? 'Bảo mật tối ưu' : 'Strong security');
  }

  List<(String, bool)> _buildRules(
    PasswordSecurityResult result,
    bool hasUsernameRule,
    bool isVi,
  ) {
    return <(String, bool)>[
      (isVi ? '≥ 8 ký tự' : '≥ 8 chars', result.isMinLength),
      (isVi ? 'Chữ hoa (A-Z)' : 'Uppercase (A-Z)', result.hasUppercase),
      (isVi ? 'Chữ thường (a-z)' : 'Lowercase (a-z)', result.hasLowercase),
      (isVi ? 'Chữ số (0-9)' : 'Number (0-9)', result.hasNumber),
      (
        isVi ? 'Ký tự đặc biệt (!@#%)' : 'Special (!@#%)',
        result.hasSpecialChar,
      ),
      if (hasUsernameRule)
        (
          AppTranslations.get('no_username_rule', lang),
          result.notContainsUsername,
        ),
    ];
  }

  Widget _buildTrack({
    required KineticColors colors,
    required bool increaseContrast,
    required double progress,
    required Color strengthColor,
  }) {
    final track = KineticProgressTrack(
      progress: progress,
      height: 7.0,
      fillColor: strengthColor,
      trackColor: colors.surface3,
      duration: KineticTokens.motionTab,
    );
    if (colors.highContrast) {
      return track;
    }
    final outlineColor = increaseContrast
        ? colors.borderControl
        : colors.textMuted;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        border: Border.all(color: outlineColor, width: 1.0),
      ),
      child: track,
    );
  }

  Widget _buildStatusSummary(
    BuildContext context, {
    required KineticColors colors,
    required Color strengthColor,
    required String strengthLabel,
    required String scoreLabel,
  }) {
    final captionStyle = KineticTypography.caption.copyWith(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: colors.textPrimary,
    );
    final scoreStyle = KineticTypography.tabular(
      captionStyle,
      platform: Theme.of(context).platform,
    );
    return Wrap(
      spacing: 5.0,
      runSpacing: 2.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ExcludeSemantics(
          child: SizedBox.square(
            dimension: 8.0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: strengthColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        Text(strengthLabel, style: captionStyle),
        Text('·', style: captionStyle),
        Text(scoreLabel, style: scoreStyle),
      ],
    );
  }

  Widget _buildProgressHeader({
    required Widget track,
    required Widget summary,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(11.5) / 11.5;
        if (scale >= 1.35 || constraints.maxWidth < 260.0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [track, const SizedBox(height: 6.0), summary],
          );
        }
        return Row(
          children: [
            Expanded(child: track),
            const SizedBox(width: 10.0),
            Flexible(child: summary),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) {
      return const SizedBox.shrink();
    }
    final colors = context.kinetic;
    final isVi = lang == AppLanguage.vi;
    final increaseContrast = NativeLiquidGlass.increaseContrastOf(context);
    final highContrast = colors.highContrast || increaseContrast;
    final result = evaluatePasswordSecurity(password, username: username);
    final trimmedUser = username?.trim().toLowerCase() ?? '';
    final hasUsernameRule = trimmedUser.length >= 3;
    final maxScore = hasUsernameRule ? 6 : 5;
    final phantomBonus = hasUsernameRule || !result.notContainsUsername ? 0 : 1;
    final displayScore = (result.score - phantomBonus).clamp(0, maxScore);
    final rawProgress = displayScore / maxScore;
    final progress = rawProgress.isFinite ? rawProgress.clamp(0.0, 1.0) : 0.0;
    final (strengthColor, strengthLabel) = _resolveStrength(
      colors: colors,
      displayScore: displayScore,
      maxScore: maxScore,
      hasUsernameRule: hasUsernameRule,
      isValid: result.isValid,
      isVi: isVi,
    );
    final scoreLabel = '$displayScore/$maxScore';
    final rules = _buildRules(result, hasUsernameRule, isVi);
    if (compact) {
      final copy = RegisterFormCopy.resolve(isVi);
      return Padding(
        padding: const EdgeInsets.only(top: 10.0, left: 2.0),
        child: result.isValid
            ? Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BladeIcon(
                      BladeIconName.check,
                      size: 16,
                      color: colors.successText,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        copy.passwordValid,
                        style: KineticTypography.caption.copyWith(
                          color: colors.successText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Semantics(
                container: true,
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.stillNeeded,
                      style: KineticTypography.caption.copyWith(
                        color: colors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final rule in rules)
                          if (!rule.$2)
                            PasswordRulePill(
                              label: rule.$1,
                              isMet: false,
                              isVi: isVi,
                            ),
                      ],
                    ),
                  ],
                ),
              ),
      );
    }
    final borderColor = highContrast
        ? colors.borderControl
        : strengthColor.withValues(alpha: 0.34);

    return Semantics(
      container: true,
      liveRegion: true,
      label: isVi ? 'Độ mạnh mật khẩu' : 'Password strength',
      value: '$strengthLabel, $scoreLabel',
      child: Padding(
        padding: const EdgeInsets.only(top: 10.0),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.surface2,
            shape: KineticTokens.squircleBorder(
              KineticTokens.radiusMD,
              side: BorderSide(
                color: borderColor,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProgressHeader(
                  track: _buildTrack(
                    colors: colors,
                    increaseContrast: increaseContrast,
                    progress: progress,
                    strengthColor: strengthColor,
                  ),
                  summary: _buildStatusSummary(
                    context,
                    colors: colors,
                    strengthColor: strengthColor,
                    strengthLabel: strengthLabel,
                    scoreLabel: scoreLabel,
                  ),
                ),
                const SizedBox(height: 10.0),
                Wrap(
                  spacing: 6.0,
                  runSpacing: 6.0,
                  children: [
                    for (final rule in rules)
                      PasswordRulePill(
                        label: rule.$1,
                        isMet: rule.$2,
                        isVi: isVi,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
