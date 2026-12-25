import 'dart:async';

import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_adaptive_shell.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/forgot/reset_password_cancel_dialog.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/forgot/reset_password_form_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.onPasswordUpdated, this.onCancel});

  final VoidCallback? onPasswordUpdated;
  final VoidCallback? onCancel;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();

  Timer? _completionTimer;
  bool _isLoading = false;
  bool _isCancelDialogOpen = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _didComplete = false;
  bool _didPop = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _completionTimer?.cancel();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String? _resolveCurrentUsername() {
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final rawUsername = user?.userMetadata?['username'];
      final metaUsername = rawUsername is String ? rawUsername.trim() : null;
      if (metaUsername != null && metaUsername.isNotEmpty) {
        return metaUsername;
      }
      return user?.email?.split('@').first;
    } catch (_) {
      return null;
    }
  }

  Future<void> _updatePassword() async {
    if (_isLoading || _didComplete || _didPop) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final fallback = isVi
        ? 'Không thể cập nhật mật khẩu. Vui lòng thử lại.'
        : 'Could not update password. Please try again.';
    final nextPassword = _passwordController.text;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(
          password: nextPassword,
          data: {'password_upgraded_v1': true},
        ),
      );
      if (!mounted || _didPop) {
        return;
      }
      _didComplete = true;
      TextInput.finishAutofillContext();
      setState(() {
        _successMessage = isVi
            ? 'Mật khẩu đã được cập nhật thành công.'
            : 'Password updated successfully.';
      });
      _completionTimer?.cancel();
      _completionTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted && !_didPop) {
          final onUpdated = widget.onPasswordUpdated;
          if (onUpdated != null) {
            onUpdated();
          } else {
            _didPop = true;
            Navigator.of(
              context,
            ).pushNamedAndRemoveUntil<void>(AppRouteNames.auth, (_) => false);
          }
        }
      });
    } on AuthException catch (error) {
      if (mounted && !_didPop) {
        setState(() {
          _errorMessage = mapPasswordUpdateAuthError(
            error.message,
            isVi: isVi,
            fallback: fallback,
          );
        });
      }
    } catch (_) {
      if (mounted && !_didPop) {
        setState(() => _errorMessage = fallback);
      }
    } finally {
      if (mounted && !_didPop) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _confirmCancel(bool isVi) async {
    if (_isLoading ||
        _didComplete ||
        _didPop ||
        _isCancelDialogOpen ||
        !mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    _isCancelDialogOpen = true;
    bool? confirmed;
    try {
      confirmed = await showResetPasswordCancelDialog(context, isVi: isVi);
    } finally {
      _isCancelDialogOpen = false;
    }
    if (confirmed != true || !mounted || _didPop || _didComplete) {
      return;
    }
    final onCancel = widget.onCancel;
    if (onCancel != null) {
      _didPop = true;
      onCancel();
      return;
    }
    final isCurrent = route?.isCurrent ?? false;
    if (navigator.mounted && isCurrent && navigator.canPop()) {
      _didPop = true;
      navigator.pop();
    }
  }

  Widget? _buildLeadingAction(bool isVi, KineticColors colors) {
    final canExit = widget.onCancel != null || Navigator.of(context).canPop();
    if (_didComplete || !canExit) {
      return null;
    }
    return KineticGlassIconButton(
      size: KineticTokens.minTouchTarget,
      visualSize: KineticTokens.iconControlVisualSize,
      label: isVi ? 'Hủy' : 'Cancel',
      icon: BladeIcon(BladeIconName.x, size: 17.0, color: colors.textPrimary),
      onPressed: () => _confirmCancel(isVi),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final colors = context.kinetic;

    return AuthAdaptiveShell(
      title: isVi ? 'Thiết lập mật khẩu mới' : 'Set new password',
      subtitle: isVi
          ? 'Tạo mật khẩu mạnh để bảo vệ hồ sơ và dữ liệu luyện tập của bạn.'
          : 'Create a strong password to secure your profile and workouts.',
      leadingAction: _buildLeadingAction(isVi, colors),
      scrollController: _scrollController,
      child: ResetPasswordFormCard(
        formKey: _formKey,
        passwordController: _passwordController,
        confirmPasswordController: _confirmPasswordController,
        passwordFocus: _passwordFocus,
        confirmFocus: _confirmFocus,
        lang: currentLang,
        username: _resolveCurrentUsername(),
        isLoading: _isLoading,
        didComplete: _didComplete,
        obscurePassword: _obscurePassword,
        obscureConfirmPassword: _obscureConfirmPassword,
        errorMessage: _errorMessage,
        successMessage: _successMessage,
        onTogglePassword: () =>
            setState(() => _obscurePassword = !_obscurePassword),
        onToggleConfirmPassword: () =>
            setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
        onSubmit: _updatePassword,
      ),
    );
  }
}
