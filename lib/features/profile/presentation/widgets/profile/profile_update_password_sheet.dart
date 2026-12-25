import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/password_validator.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_password_field.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_password_strength_meter.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_recovery_parts.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<bool?> showProfileUpdatePasswordSheet(
  BuildContext context, {
  required AppLanguage currentLang,
  bool isSecurityUpgrade = false,
}) {
  return showKineticGlassSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ProfileUpdatePasswordSheet(
      currentLang: currentLang,
      isSecurityUpgrade: isSecurityUpgrade,
    ),
  );
}

class ProfileUpdatePasswordSheet extends StatefulWidget {
  const ProfileUpdatePasswordSheet({
    super.key,
    required this.currentLang,
    this.isSecurityUpgrade = false,
  });

  final AppLanguage currentLang;
  final bool isSecurityUpgrade;

  @override
  State<ProfileUpdatePasswordSheet> createState() =>
      _ProfileUpdatePasswordSheetState();
}

class _ProfileUpdatePasswordSheetState
    extends State<ProfileUpdatePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _confirmFocusNode = FocusNode();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    _passwordFocusNode.dispose();
    _confirmFocusNode.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (_isLoading || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final lang = widget.currentLang;
    final fallbackError = lang == AppLanguage.vi
        ? 'Không thể cập nhật mật khẩu. Vui lòng thử lại.'
        : 'Could not update password. Please try again.';
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          password: _passwordController.text,
          data: const {'password_upgraded_v1': true},
        ),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on AuthException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = sanitizeProfileAuthError(error.message, fallbackError);
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = fallbackError;
        _isLoading = false;
      });
    }
  }

  String _resolveTitle(AppLanguage lang) {
    if (widget.isSecurityUpgrade) {
      return AppTranslations.get('security_upgrade_title', lang);
    }
    return lang == AppLanguage.vi ? 'Đổi mật khẩu mới' : 'Change password';
  }

  String _resolveSubtitle(AppLanguage lang) {
    if (widget.isSecurityUpgrade) {
      return AppTranslations.get('security_upgrade_desc', lang);
    }
    return lang == AppLanguage.vi
        ? 'Tạo mật khẩu mới đáp ứng tiêu chuẩn bảo mật.'
        : 'Create a new password that meets security standards.';
  }

  Widget _buildActions(BuildContext context, AppLanguage lang) {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340;
    final cancelButton = KineticButton(
      label: AppTranslations.get('cancel', lang),
      variant: KineticButtonVariant.secondary,
      onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
    );
    final submitButton = KineticButton(
      label: AppTranslations.get('update_password_action', lang),
      icon: BladeIcon.iconDataFor(BladeIconName.shield),
      variant: KineticButtonVariant.primary,
      isLoading: _isLoading,
      onPressed: _isLoading ? null : _updatePassword,
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [submitButton, const SizedBox(height: 10), cancelButton],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelButton),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: submitButton),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final lang = widget.currentLang;
    final isVi = lang == AppLanguage.vi;
    final currentUser = getSafeProfileUser();
    final username =
        currentUser?.userMetadata?['username']?.toString() ??
        currentUser?.email?.split('@').first;

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
      child: SingleChildScrollView(
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _resolveTitle(lang),
                  textAlign: TextAlign.start,
                  style: KineticTypography.headlineMedium.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _resolveSubtitle(lang),
                  textAlign: TextAlign.start,
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                ProfilePasswordField(
                  controller: _passwordController,
                  focusNode: _passwordFocusNode,
                  label: AppTranslations.get('new_password', lang),
                  prefixIcon: BladeIconName.lock,
                  obscured: _obscurePassword,
                  enabled: !_isLoading,
                  isVi: isVi,
                  textInputAction: TextInputAction.next,
                  onToggleVisibility: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  validator: (val) =>
                      validatePasswordStrict(val, lang, username: username),
                  onSubmitted: (_) => _confirmFocusNode.requestFocus(),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _passwordController,
                  builder: (_, value, _) => ProfilePasswordStrengthMeter(
                    password: value.text,
                    lang: lang,
                    username: username,
                  ),
                ),
                const SizedBox(height: 14),
                ProfilePasswordField(
                  controller: _confirmController,
                  focusNode: _confirmFocusNode,
                  label: AppTranslations.get('confirm_password', lang),
                  prefixIcon: BladeIconName.shield,
                  obscured: _obscureConfirm,
                  enabled: !_isLoading,
                  isVi: isVi,
                  textInputAction: TextInputAction.done,
                  onToggleVisibility: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                  validator: (val) {
                    if (val != _passwordController.text) {
                      return AppTranslations.get('password_mismatch', lang);
                    }
                    return null;
                  },
                  onSubmitted: (_) => _updatePassword(),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  ProfileRecoveryBanner(message: _errorMessage!, isError: true),
                ],
                const SizedBox(height: 20),
                _buildActions(context, lang),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
