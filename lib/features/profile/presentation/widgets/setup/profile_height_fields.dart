import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_input_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class ProfileHeightFields extends StatelessWidget {
  const ProfileHeightFields({
    super.key,
    required this.useMetricUnits,
    required this.currentLang,
    required this.heightController,
    required this.feetController,
    required this.inchesController,
    required this.heightFocus,
    required this.feetFocus,
    required this.inchesFocus,
    required this.ageFocus,
    required this.enabled,
  });

  final bool useMetricUnits;
  final AppLanguage currentLang;
  final TextEditingController heightController;
  final TextEditingController feetController;
  final TextEditingController inchesController;
  final FocusNode heightFocus;
  final FocusNode feetFocus;
  final FocusNode inchesFocus;
  final FocusNode ageFocus;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final isVi = currentLang == AppLanguage.vi;
    if (useMetricUnits) {
      return ProfileSetupInputField(
        controller: heightController,
        focusNode: heightFocus,
        label: AppTranslations.get('height', currentLang),
        placeholder: 'cm',
        icon: BladeIconName.units,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        isNumeric: true,
        enabled: enabled,
        onSubmitted: (_) => ageFocus.requestFocus(),
        validator: (value) => validateHeightCm(value, isVi),
      );
    }

    final feetField = ProfileSetupInputField(
      controller: feetController,
      focusNode: feetFocus,
      label: isVi ? 'Feet (ft)' : 'Feet',
      placeholder: 'ft',
      icon: BladeIconName.units,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      isNumeric: true,
      enabled: enabled,
      onSubmitted: (_) => inchesFocus.requestFocus(),
      validator: (value) =>
          validateImperialHeight(value, inchesController.text, isVi),
    );
    final inchesField = ProfileSetupInputField(
      controller: inchesController,
      focusNode: inchesFocus,
      label: isVi ? 'Inch (in)' : 'Inches',
      placeholder: 'in',
      icon: BladeIconName.units,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.next,
      isNumeric: true,
      enabled: enabled,
      onSubmitted: (_) => ageFocus.requestFocus(),
      validator: (value) =>
          validateImperialHeight(feetController.text, value, isVi),
    );

    final stacked =
        resolveSetupTextScale(context, 14.0) >= 1.5 ||
        MediaQuery.sizeOf(context).width < 340;
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          feetField,
          const SizedBox(height: KineticTokens.spaceSM),
          inchesField,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: feetField),
        const SizedBox(width: KineticTokens.spaceSM),
        Expanded(child: inchesField),
      ],
    );
  }
}
