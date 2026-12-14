import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

class ProfilePasswordField extends StatelessWidget {
  const ProfilePasswordField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.prefixIcon,
    required this.obscured,
    required this.enabled,
    required this.isVi,
    required this.textInputAction,
    required this.onToggleVisibility,
    required this.validator,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final BladeIconName prefixIcon;
  final bool obscured;
  final bool enabled;
  final bool isVi;
  final TextInputAction textInputAction;
  final VoidCallback onToggleVisibility;
  final FormFieldValidator<String> validator;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final toggleLabel = obscured
        ? (isVi ? 'Hiện mật khẩu' : 'Show password')
        : (isVi ? 'Ẩn mật khẩu' : 'Hide password');

    return KineticFormField(
      controller: controller,
      focusNode: focusNode,
      label: label,
      placeholder: '••••••••',
      obscureText: obscured,
      enabled: enabled,
      autofillHints: const [AutofillHints.newPassword],
      textInputAction: textInputAction,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      prefix: BladeIcon(prefixIcon, color: colors.textSecondary, size: 18),
      suffix: Semantics(
        button: true,
        enabled: enabled,
        label: toggleLabel,
        excludeSemantics: true,
        onTap: enabled ? onToggleVisibility : null,
        child: KineticPressable(
          onTap: enabled ? onToggleVisibility : null,
          haptic: true,
          minWidth: KineticTokens.minTouchTarget,
          minHeight: KineticTokens.minTouchTarget,
          pressedOpacity: 0.60,
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          child: Center(
            child: BladeIcon(
              obscured ? BladeIconName.eye : BladeIconName.eyeOff,
              color: colors.textSecondary,
              size: 19,
            ),
          ),
        ),
      ),
      validator: validator,
      onSubmitted: onSubmitted,
    );
  }
}
