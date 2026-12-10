import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_input_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class ProfileAgeField extends StatelessWidget {
  const ProfileAgeField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.currentLang,
    required this.enabled,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final AppLanguage currentLang;
  final bool enabled;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    return ProfileSetupInputField(
      controller: controller,
      focusNode: focusNode,
      label: AppTranslations.get('age', currentLang),
      placeholder: AppTranslations.get('years_old', currentLang),
      icon: BladeIconName.cal,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      isNumeric: true,
      enabled: enabled,
      onSubmitted: (_) => onSubmit(),
      validator: (value) => validateAge(value, isVi),
    );
  }
}
