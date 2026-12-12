import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_biometric_tile.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class KineticBiometricsBento extends StatelessWidget {
  const KineticBiometricsBento({
    super.key,
    required this.profile,
    required this.useMetricUnits,
    required this.onEdit,
    required this.currentLang,
  });

  final UserProfile? profile;
  final bool useMetricUnits;
  final VoidCallback onEdit;
  final AppLanguage currentLang;

  String _formatWeight(double kg) {
    if (!kg.isFinite || kg <= 0) {
      return '--';
    }
    if (useMetricUnits) {
      return '${kg.toStringAsFixed(1)} kg';
    }
    final lb = kg * 2.20462;
    if (!lb.isFinite) {
      return '--';
    }
    return '${lb.toStringAsFixed(1)} lb';
  }

  String _formatHeight(double heightM) {
    if (!heightM.isFinite || heightM <= 0) {
      return '--';
    }
    if (useMetricUnits) {
      return '${heightM.toStringAsFixed(2)} m';
    }
    final rawInches = heightM * 39.3701;
    if (!rawInches.isFinite) {
      return '--';
    }
    final totalInches = rawInches.round();
    final feet = totalInches ~/ 12;
    final inches = totalInches % 12;
    return '$feet\'$inches"';
  }

  String _formatGender(String gender) {
    final isVi = currentLang == AppLanguage.vi;
    switch (gender.toLowerCase()) {
      case 'male':
        return isVi ? 'Nam' : 'Male';
      case 'female':
        return isVi ? 'Nữ' : 'Female';
      default:
        return gender.trim().isEmpty ? '--' : gender;
    }
  }

  String _formatAgeAndGender(int age, String gender) {
    final ageText = age > 0 ? '$age' : '--';
    return '$ageText • ${_formatGender(gender)}';
  }

  (String, String?, Color?) _resolveBmi(double bmiVal, KineticColors colors) {
    if (!bmiVal.isFinite || bmiVal <= 0) {
      return ('--', null, null);
    }
    final isVi = currentLang == AppLanguage.vi;
    final formatted = bmiVal.toStringAsFixed(1);
    if (bmiVal < 18.5) {
      return (formatted, isVi ? 'Hơi gầy' : 'Underweight', colors.primary);
    }
    if (bmiVal < 24.9) {
      return (formatted, isVi ? 'Chuẩn' : 'Normal', colors.successText);
    }
    if (bmiVal < 29.9) {
      return (
        formatted,
        isVi ? 'Hơi thừa cân' : 'Overweight',
        colors.tertiaryText,
      );
    }
    return (formatted, isVi ? 'Cần cải thiện' : 'High', colors.dangerText);
  }

  Widget _buildEmptyCard(KineticColors colors, bool isVi) {
    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      borderRadius: KineticTokens.radiusHero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: ShapeDecoration(
              color: colors.primary.withValues(
                alpha: colors.isDark ? 0.18 : 0.11,
              ),
              shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
            ),
            child: Center(
              child: BladeIcon(
                BladeIconName.heart,
                size: 20,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          Text(
            isVi ? 'Chưa thiết lập chỉ số cơ thể' : 'Biometrics not set up',
            style: KineticTypography.headlineSmall.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: KineticTokens.spaceXXS),
          Text(
            isVi
                ? 'Thêm chiều cao, cân nặng và giới tính để ước lượng bước trong nhà và calo.'
                : 'Add height, weight, and gender for indoor stride and calorie estimates.',
            style: KineticTypography.bodySmall.copyWith(
              color: colors.textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: KineticTokens.spaceMD),
          KineticButton(
            label: isVi ? 'Thiết lập chỉ số' : 'Set up biometrics',
            icon: BladeIcon.iconDataFor(BladeIconName.plus),
            isFullWidth: false,
            height: KineticTokens.buttonHeight,
            onPressed: onEdit,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final currentProfile = profile;
    if (currentProfile == null) {
      return _buildEmptyCard(colors, isVi);
    }
    final hasValidBodySize =
        currentProfile.weightKg.isFinite &&
        currentProfile.weightKg > 0 &&
        currentProfile.heightM.isFinite &&
        currentProfile.heightM > 0;
    final (bmiText, bmiBadge, bmiColor) = hasValidBodySize
        ? _resolveBmi(currentProfile.bmi, colors)
        : ('--', null, null);
    final footnote = isVi
        ? 'Chiều cao và giới tính giúp ước lượng độ dài sải chân khi chạy trong nhà; cân nặng hỗ trợ ước tính calo.'
        : 'Height and gender help estimate indoor stride length; weight helps estimate calories burned.';

    return KineticCard(
      useLiquidGlass: false,
      padding: const EdgeInsets.fromLTRB(
        KineticTokens.spaceMD,
        KineticTokens.spaceXS,
        KineticTokens.spaceMD,
        KineticTokens.spaceMD,
      ),
      borderRadius: KineticTokens.radiusHero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    BladeIcon(
                      BladeIconName.heart,
                      size: 14,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        AppTranslations.get('biometric_data', currentLang),
                        style: KineticTypography.cardEyebrowOf(
                          colors,
                          color: colors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              KineticTextAction(
                label: isVi ? 'Chỉnh sửa' : 'Edit',
                leadingIcon: BladeIconName.edit,
                fontSize: 13,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                semanticsLabel: isVi ? 'Chỉnh sửa chỉ số' : 'Edit biometrics',
                onPressed: onEdit,
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXXS),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ProfileBiometricTile(
                  icon: BladeIconName.sliders,
                  label: AppTranslations.get('weight', currentLang),
                  value: _formatWeight(currentProfile.weightKg),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceXS),
              Expanded(
                child: ProfileBiometricTile(
                  icon: BladeIconName.units,
                  label: AppTranslations.get('height', currentLang),
                  value: _formatHeight(currentProfile.heightM),
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceXS),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ProfileBiometricTile(
                  icon: BladeIconName.user,
                  label: AppTranslations.get('age', currentLang),
                  value: _formatAgeAndGender(
                    currentProfile.age,
                    currentProfile.gender,
                  ),
                ),
              ),
              const SizedBox(width: KineticTokens.spaceXS),
              Expanded(
                child: ProfileBiometricTile(
                  icon: BladeIconName.pulse,
                  label: 'BMI',
                  value: bmiText,
                  badgeLabel: bmiBadge,
                  badgeColor: bmiColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          Text(
            footnote,
            style: KineticTypography.caption.copyWith(
              color: colors.textMuted,
              fontSize: 11,
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }
}
