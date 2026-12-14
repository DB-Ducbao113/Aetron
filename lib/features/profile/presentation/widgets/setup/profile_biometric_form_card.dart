import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_age_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_gender_selector.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_height_fields.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_input_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class ProfileBiometricFormCard extends StatelessWidget {
  const ProfileBiometricFormCard({
    super.key,
    required this.currentLang,
    required this.useMetricUnits,
    required this.hideDisplayNameField,
    required this.enabled,
    required this.selectedGender,
    required this.displayNameController,
    required this.weightController,
    required this.heightController,
    required this.heightFeetController,
    required this.heightInchesController,
    required this.ageController,
    required this.displayNameFocus,
    required this.weightFocus,
    required this.heightFocus,
    required this.heightFeetFocus,
    required this.heightInchesFocus,
    required this.ageFocus,
    required this.onGenderChanged,
    required this.onSubmit,
  });

  final AppLanguage currentLang;
  final bool useMetricUnits;
  final bool hideDisplayNameField;
  final bool enabled;
  final String selectedGender;
  final TextEditingController displayNameController;
  final TextEditingController weightController;
  final TextEditingController heightController;
  final TextEditingController heightFeetController;
  final TextEditingController heightInchesController;
  final TextEditingController ageController;
  final FocusNode displayNameFocus;
  final FocusNode weightFocus;
  final FocusNode heightFocus;
  final FocusNode heightFeetFocus;
  final FocusNode heightInchesFocus;
  final FocusNode ageFocus;
  final ValueChanged<String> onGenderChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final highContrast = isSetupHighContrast(context, colors);
    final nextAfterWeight = useMetricUnits ? heightFocus : heightFeetFocus;

    return KineticCard(
      useLiquidGlass: false,
      borderRadius: KineticTokens.radiusCardLarge,
      padding: const EdgeInsets.all(KineticTokens.spaceLG),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ExcludeSemantics(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colors.primaryTint,
                  border: Border.all(
                    color: highContrast
                        ? colors.borderControl
                        : colors.borderAccent,
                    width: highContrast ? 1.5 : 0.5,
                  ),
                ),
                child: Center(
                  child: BladeIcon(
                    BladeIconName.user,
                    color: colors.primary,
                    size: 28,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: KineticTokens.spaceLG),
          if (!hideDisplayNameField) ...[
            ProfileSetupInputField(
              controller: displayNameController,
              focusNode: displayNameFocus,
              label: AppTranslations.get('display_name', currentLang),
              placeholder: AppTranslations.get(
                'display_name_hint',
                currentLang,
              ),
              icon: BladeIconName.user,
              keyboardType: TextInputType.name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              enabled: enabled,
              clearable: true,
              onSubmitted: (_) => weightFocus.requestFocus(),
              validator: (value) =>
                  validateProfileDisplayName(value, currentLang),
            ),
            const SizedBox(height: KineticTokens.spaceSM),
          ],
          ProfileSetupInputField(
            controller: weightController,
            focusNode: weightFocus,
            label: AppTranslations.get('weight', currentLang),
            placeholder: useMetricUnits ? 'kg' : 'lb',
            icon: BladeIconName.pulse,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            isNumeric: true,
            enabled: enabled,
            onSubmitted: (_) => nextAfterWeight.requestFocus(),
            validator: (value) => validateWeight(value, useMetricUnits, isVi),
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          ProfileHeightFields(
            useMetricUnits: useMetricUnits,
            currentLang: currentLang,
            heightController: heightController,
            feetController: heightFeetController,
            inchesController: heightInchesController,
            heightFocus: heightFocus,
            feetFocus: heightFeetFocus,
            inchesFocus: heightInchesFocus,
            ageFocus: ageFocus,
            enabled: enabled,
          ),
          const SizedBox(height: KineticTokens.spaceSM),
          ProfileAgeField(
            controller: ageController,
            focusNode: ageFocus,
            currentLang: currentLang,
            enabled: enabled,
            onSubmit: onSubmit,
          ),
          const SizedBox(height: KineticTokens.spaceLG),
          ProfileGenderSelector(
            selectedGender: selectedGender,
            currentLang: currentLang,
            enabled: enabled,
            onChanged: onGenderChanged,
          ),
        ],
      ),
    );
  }
}
