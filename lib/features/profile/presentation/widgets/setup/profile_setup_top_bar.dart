import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_biometric_form_card.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_form_controller.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_unit_segmented.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/widgets.dart';

String profileSetupSubtitleText(AppLanguage currentLang) =>
    currentLang == AppLanguage.vi
    ? 'Giúp ước lượng bước chạy và calo chính xác hơn'
    : 'Used to estimate stride length and calories';

double estimateProfileSetupHeaderInset(
  BuildContext context,
  AppLanguage currentLang,
  double horizontalPadding,
) {
  final subtitleHeight = measureProfileHeaderTextHeight(
    context,
    text: profileSetupSubtitleText(currentLang),
    style: KineticTypography.bodySmall,
    maxWidth: MediaQuery.sizeOf(context).width - horizontalPadding * 2,
  );
  return estimateProfileHeaderInset(context, bottomExtent: subtitleHeight);
}

class ProfileSetupScrollBody extends StatelessWidget {
  const ProfileSetupScrollBody({
    super.key,
    required this.formKey,
    required this.scrollController,
    required this.fields,
    required this.currentLang,
    required this.useMetricUnits,
    required this.isEditing,
    required this.hideDisplayNameField,
    required this.isSaving,
    required this.isBusy,
    required this.selectedGender,
    required this.horizontalPadding,
    this.topPadding = KineticTokens.spaceSM,
    required this.bottomPadding,
    required this.onUnitsChanged,
    required this.onGenderChanged,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final ScrollController scrollController;
  final ProfileSetupFieldBundle fields;
  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool isEditing;
  final bool hideDisplayNameField;
  final bool isSaving;
  final bool isBusy;
  final String selectedGender;
  final double horizontalPadding;
  final double topPadding;
  final double bottomPadding;
  final ValueChanged<bool> onUnitsChanged;
  final ValueChanged<String> onGenderChanged;
  final VoidCallback onSubmit;

  String _submitLabel() {
    if (currentLang == AppLanguage.vi) {
      return isEditing ? 'Cập nhật hồ sơ' : 'Lưu hồ sơ';
    }
    return isEditing ? 'Update profile' : 'Save profile';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,
      child: SingleChildScrollView(
        controller: scrollController,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          topPadding,
          horizontalPadding,
          bottomPadding,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KineticEntrance(
                    index: 0,
                    child: ProfileUnitSegmented(
                      useMetricUnits: useMetricUnits,
                      onChanged: onUnitsChanged,
                      currentLang: currentLang,
                      enabled: !isBusy,
                    ),
                  ),
                  const SizedBox(height: KineticTokens.spaceMD),
                  KineticEntrance(
                    index: 1,
                    child: ProfileBiometricFormCard(
                      currentLang: currentLang,
                      useMetricUnits: useMetricUnits,
                      hideDisplayNameField: hideDisplayNameField,
                      enabled: !isBusy,
                      selectedGender: selectedGender,
                      displayNameController: fields.displayName,
                      weightController: fields.weight,
                      heightController: fields.height,
                      heightFeetController: fields.heightFeet,
                      heightInchesController: fields.heightInches,
                      ageController: fields.age,
                      displayNameFocus: fields.displayNameFocus,
                      weightFocus: fields.weightFocus,
                      heightFocus: fields.heightFocus,
                      heightFeetFocus: fields.heightFeetFocus,
                      heightInchesFocus: fields.heightInchesFocus,
                      ageFocus: fields.ageFocus,
                      onGenderChanged: onGenderChanged,
                      onSubmit: onSubmit,
                    ),
                  ),
                  const SizedBox(height: KineticTokens.spaceXL),
                  KineticEntrance(
                    index: 2,
                    child: KineticButton(
                      label: _submitLabel(),
                      variant: KineticButtonVariant.primary,
                      height: KineticTokens.buttonHeightHero,
                      isLoading: isSaving,
                      onPressed: isBusy ? null : onSubmit,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ProfileSetupTopBar extends StatelessWidget {
  const ProfileSetupTopBar({
    super.key,
    required this.currentLang,
    required this.isEditing,
    required this.scrolled,
    required this.horizontalPadding,
    required this.onBack,
    required this.onLogout,
    this.actionsEnabled = true,
  });

  final AppLanguage currentLang;
  final bool isEditing;
  final bool scrolled;
  final bool actionsEnabled;
  final double horizontalPadding;
  final VoidCallback onBack;
  final VoidCallback onLogout;

  Widget? _buildLeading(KineticColors colors, bool isVi) {
    if (!isEditing) {
      return null;
    }
    return KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      blurBackdrop: !scrolled,
      label: isVi ? 'Quay lại' : 'Back',
      onPressed: onBack,
      icon: BladeIcon(
        BladeIconName.chevL,
        size: 18,
        color: colors.textPrimary,
        strokeWidth: 1.8,
      ),
    );
  }

  Widget? _buildTrailing(KineticColors colors, bool isVi) {
    if (isEditing) {
      return null;
    }
    final button = KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      blurBackdrop: !scrolled,
      label: isVi ? 'Đăng xuất' : 'Sign out',
      onPressed: onLogout,
      icon: BladeIcon(
        BladeIconName.logout,
        color: colors.textSecondary,
        size: 18,
        strokeWidth: 1.7,
      ),
    );
    if (actionsEnabled) {
      return button;
    }
    return Semantics(
      enabled: false,
      child: IgnorePointer(child: Opacity(opacity: 0.45, child: button)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final title = isEditing
        ? AppTranslations.get('edit_profile', currentLang)
        : AppTranslations.get('profile', currentLang);
    final subtitle = profileSetupSubtitleText(currentLang);
    final subtitleColor = scrolled
        ? colors.textMutedOnGlass
        : colors.textSecondary;

    return KineticScrollEdgeHeader(
      title: title,
      scrolled: scrolled,
      padding: EdgeInsets.fromLTRB(horizontalPadding, 8, horizontalPadding, 8),
      leading: _buildLeading(colors, isVi),
      trailing: _buildTrailing(colors, isVi),
      bottom: Text(
        subtitle,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: isEditing ? TextAlign.center : TextAlign.start,
        style: KineticTypography.bodySmall.copyWith(color: subtitleColor),
      ),
    );
  }
}
