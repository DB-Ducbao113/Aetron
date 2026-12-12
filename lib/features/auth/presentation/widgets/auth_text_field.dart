import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_field_label.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.label,
    this.focusNode,
    this.obscureText = false,
    this.onToggleObscure,
    this.toggleShowLabel,
    this.toggleHideLabel,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.validator,
    this.enabled = true,
    this.semanticsLabel,
  });

  final TextEditingController controller;
  final String hintText;
  final BladeIconName prefixIcon;
  final String? label;
  final FocusNode? focusNode;
  final bool obscureText;
  final VoidCallback? onToggleObscure;
  final String? toggleShowLabel;
  final String? toggleHideLabel;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;
  final bool enabled;
  final String? semanticsLabel;

  Widget? _buildSuffix(KineticColors colors) {
    final toggle = onToggleObscure;
    if (toggle == null) {
      return null;
    }
    final iconName = obscureText ? BladeIconName.eye : BladeIconName.eyeOff;
    final showText = toggleShowLabel ?? 'Show password';
    final hideText = toggleHideLabel ?? 'Hide password';
    final actionLabel = obscureText ? showText : hideText;
    return Semantics(
      button: true,
      toggled: !obscureText,
      enabled: enabled,
      label: actionLabel,
      excludeSemantics: true,
      onTap: enabled ? toggle : null,
      child: KineticPressable(
        onTap: enabled ? toggle : null,
        haptic: true,
        pressedOpacity: 0.56,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
        child: Center(
          widthFactor: 1.0,
          child: BladeIcon(iconName, size: 19.0, color: colors.textSecondary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final hasToggle = onToggleObscure != null;
    final innerRadius = KineticTokens.concentricRadius(
      KineticTokens.radiusAuthFormCard,
      KineticTokens.spaceMD,
    );
    final padding = hasToggle
        ? const EdgeInsets.fromLTRB(14.0, 2.0, 4.0, 2.0)
        : const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0);
    final fieldLabel = label;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (fieldLabel != null && fieldLabel.isNotEmpty)
          AuthFieldLabel(fieldLabel),
        KineticFormField(
          controller: controller,
          focusNode: focusNode,
          placeholder: hintText,
          prefix: BladeIcon(
            prefixIcon,
            size: 18.0,
            color: colors.textSecondary,
          ),
          suffix: _buildSuffix(colors),
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          inputFormatters: inputFormatters,
          enabled: enabled,
          borderRadius: innerRadius,
          contentPadding: padding,
          semanticsLabel: semanticsLabel ?? fieldLabel ?? hintText,
          style: KineticTypography.bodyLarge.copyWith(
            fontSize: 16.0,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
          ),
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          validator: validator,
        ),
      ],
    );
  }
}
