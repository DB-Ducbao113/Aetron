import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class ProfileSetupInputField extends StatelessWidget {
  const ProfileSetupInputField({
    super.key,
    required this.controller,
    required this.label,
    required this.placeholder,
    required this.icon,
    required this.keyboardType,
    required this.validator,
    this.focusNode,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.maxLength,
    this.isNumeric = false,
    this.enabled = true,
    this.clearable = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String label;
  final String placeholder;
  final BladeIconName icon;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final int? maxLength;
  final bool isNumeric;
  final bool enabled;
  final bool clearable;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String> validator;

  Widget _buildField(KineticColors colors, TextStyle style) {
    return KineticFormField(
      controller: controller,
      focusNode: focusNode,
      label: label,
      placeholder: placeholder,
      prefix: BladeIcon(icon, color: colors.primary, size: 18),
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      autofillHints: autofillHints,
      maxLength: maxLength,
      enabled: enabled,
      clearable: clearable,
      style: style,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onSubmitted: onSubmitted,
      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final baseStyle = KineticTypography.bodyLarge.copyWith(
      fontSize: 16.0,
      color: colors.textPrimary,
      fontWeight: FontWeight.w600,
    );
    if (!isNumeric) {
      return _buildField(colors, baseStyle);
    }
    final tabularStyle = KineticTypography.tabular(
      baseStyle,
      platform: platform,
    );
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (_, value, _) {
        final style = value.text.isEmpty ? baseStyle : tabularStyle;
        return _buildField(colors, style);
      },
    );
  }
}
