import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_input_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_validators.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/tabular_text_span_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class AthleteNameCard extends StatelessWidget {
  const AthleteNameCard({
    super.key,
    required this.formKey,
    required this.controller,
    required this.focusNode,
    required this.isVi,
    required this.enabled,
    required this.errorMessage,
    required this.onSubmitted,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isVi;
  final bool enabled;
  final String? errorMessage;
  final VoidCallback onSubmitted;

  Widget _buildErrorBanner(KineticColors colors, bool highContrast) {
    final message = errorMessage;
    if (message == null || message.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: KineticTokens.spaceSM),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: KineticTokens.spaceSM,
            vertical: 10,
          ),
          decoration: ShapeDecoration(
            color: colors.dangerText.withValues(alpha: 0.12),
            shape: KineticTokens.squircleBorder(
              KineticTokens.radiusMD,
              side: BorderSide(
                color: colors.dangerText,
                width: highContrast ? 1.5 : 0.5,
              ),
            ),
          ),
          child: Row(
            children: [
              BladeIcon(BladeIconName.info, size: 16, color: colors.dangerText),
              const SizedBox(width: KineticTokens.spaceXS),
              Expanded(
                child: Text(
                  message,
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final platform = Theme.of(context).platform;
    final highContrast = isSetupHighContrast(context, colors);
    final label = isVi ? 'Tên hiển thị' : 'Display name';
    final placeholder = isVi ? 'Nhập họ và tên của bạn' : 'Enter your name';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: ExcludeSemantics(
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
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
              child: BladeIcon(
                BladeIconName.user,
                color: colors.primary,
                size: 32,
              ),
            ),
          ),
        ),
        const SizedBox(height: KineticTokens.spaceLG),
        Text(
          isVi ? 'Bạn tên là gì?' : 'What should\nwe call you?',
          style: KineticTypography.headlineLarge.copyWith(
            color: colors.textPrimary,
            height: 1.15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceXS),
        Text(
          isVi
              ? 'Đây là tên Aetron sẽ dùng để chào bạn khi tập luyện.'
              : 'This is how Aetron will greet you during your training.',
          style: KineticTypography.bodyMedium.copyWith(
            color: colors.textSecondary,
            height: 1.38,
          ),
        ),
        const SizedBox(height: KineticTokens.spaceLG),
        KineticCard(
          useLiquidGlass: false,
          borderRadius: KineticTokens.radiusCardLarge,
          padding: const EdgeInsets.all(KineticTokens.spaceMD),
          child: AutofillGroup(
            child: Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProfileSetupInputField(
                    controller: controller,
                    focusNode: focusNode,
                    label: label,
                    placeholder: placeholder,
                    icon: BladeIconName.user,
                    keyboardType: TextInputType.name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.name],
                    maxLength: kOnboardingDisplayNameMaxLength,
                    enabled: enabled,
                    clearable: true,
                    onSubmitted: (_) => onSubmitted(),
                    validator: (value) =>
                        validateOnboardingDisplayName(value, isVi),
                  ),
                  const SizedBox(height: 6),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                    builder: (_, value, _) {
                      final count = value.text.trim().length;
                      final unit = isVi ? 'ký tự' : 'characters';
                      return buildTabularMixedText(
                        '$count / $kOnboardingDisplayNameMaxLength $unit',
                        textAlign: TextAlign.end,
                        baseStyle: KineticTypography.caption.copyWith(
                          color: colors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                        platform: platform,
                      );
                    },
                  ),
                  _buildErrorBanner(colors, highContrast),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
