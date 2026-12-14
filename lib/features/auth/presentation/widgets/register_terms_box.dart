import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class RegisterTermsBox extends StatelessWidget {
  const RegisterTermsBox({
    super.key,
    required this.accepted,
    required this.hasError,
    required this.isVi,
    required this.enabled,
    required this.onChanged,
    required this.onOpenTerms,
    required this.onOpenPrivacy,
  });

  final bool accepted;
  final bool hasError;
  final bool isVi;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenTerms;
  final VoidCallback onOpenPrivacy;

  Color _resolveBorderColor(KineticColors colors, bool highContrast) {
    if (hasError) {
      return colors.dangerText;
    }
    if (highContrast) {
      return colors.borderControl;
    }
    if (accepted) {
      return colors.primary.withValues(alpha: 0.55);
    }
    return colors.borderSubtle;
  }

  Widget _buildCheckbox() {
    final label = isVi
        ? 'Đồng ý với Điều khoản và Chính sách bảo mật'
        : 'Agree to Terms and Privacy Policy';
    return KineticCheckbox(
      value: accepted,
      semanticsLabel: label,
      onChanged: enabled ? onChanged : null,
    );
  }

  Widget _buildLink({
    required KineticColors colors,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      link: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: KineticPressable(
        onTap: enabled ? onTap : null,
        haptic: true,
        pressedOpacity: 0.52,
        minWidth: KineticTokens.minTouchTarget,
        minHeight: KineticTokens.minTouchTarget,
        padding: const EdgeInsets.symmetric(horizontal: 2.0),
        borderRadius: BorderRadius.circular(KineticTokens.radiusSM),
        child: Center(
          widthFactor: 1.0,
          child: Text(
            label,
            style: KineticTypography.bodySmall.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: colors.primary,
              decoration: TextDecoration.underline,
              decorationColor: colors.primary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final borderColor = _resolveBorderColor(colors, highContrast);
    final borderWidth = hasError || highContrast ? 1.5 : 0.5;
    final prefixText = isVi ? 'Tôi đồng ý với ' : 'I agree to the ';
    final termsText = isVi ? 'Điều khoản' : 'Terms';
    final privacyText = isVi ? 'Chính sách bảo mật' : 'Privacy Policy';
    final copyStyle = KineticTypography.bodySmall.copyWith(
      fontSize: 12.5,
      color: colors.textSecondary,
      height: 1.35,
    );

    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surface2,
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusMD,
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: enabled ? () => onChanged(!accepted) : null,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: KineticTokens.buttonHeightHero,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4.0, 4.0, 12.0, 4.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildCheckbox(),
                const SizedBox(width: 4.0),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(prefixText, style: copyStyle),
                      _buildLink(
                        colors: colors,
                        label: termsText,
                        onTap: onOpenTerms,
                      ),
                      Text(' & ', style: copyStyle),
                      _buildLink(
                        colors: colors,
                        label: privacyText,
                        onTap: onOpenPrivacy,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
