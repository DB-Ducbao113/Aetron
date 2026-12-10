import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/account_auth_callback.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_adaptive_shell.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/forgot/forgot_password_input_view.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/forgot/forgot_password_success_view.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

export 'reset_password_screen.dart' show ResetPasswordScreen;

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailController = TextEditingController();
  final _emailFocus = FocusNode();
  final _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();

  Timer? _resendTimer;
  bool _isLoading = false;
  bool _isOpeningEmail = false;
  bool _isSent = false;
  bool _didPop = false;
  int _resendCountdown = 0;
  String? _sentEmail;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail ?? '';
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _emailController.dispose();
    _emailFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleResendTimer() {
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _didPop) {
        timer.cancel();
        return;
      }
      if (_resendCountdown <= 1) {
        timer.cancel();
        setState(() => _resendCountdown = 0);
        return;
      }
      setState(() => _resendCountdown--);
    });
  }

  String _mapAuthError(String raw, bool isVi) {
    final lower = raw.toLowerCase();
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return isVi
          ? 'Bạn đã gửi yêu cầu quá nhiều lần. Vui lòng đợi trong giây lát.'
          : 'Too many requests. Please wait before trying again.';
    }
    if (lower.contains('not found') || lower.contains('user not found')) {
      return isVi
          ? 'Không tìm thấy tài khoản với email này.'
          : 'No account found with this email.';
    }
    final fallback = isVi
        ? 'Không thể gửi email khôi phục. Vui lòng thử lại.'
        : 'Could not send reset email. Please try again.';
    return sanitizeAuthErrorMessage(raw, fallback: fallback);
  }

  String? _resolveTargetEmail(bool isVi) {
    if (!_isSent) {
      if (!(_formKey.currentState?.validate() ?? false)) {
        return null;
      }
      final trimmed = _emailController.text.trim();
      final error = validateRecoveryEmail(trimmed, isVi: isVi);
      return error == null ? trimmed : null;
    }
    final target = (_sentEmail ?? _emailController.text).trim();
    final error = validateRecoveryEmail(target, isVi: isVi);
    return error == null ? target : null;
  }

  bool _isOnCooldownFor(String targetEmail) {
    final previous = _sentEmail;
    if (_resendCountdown <= 0 || previous == null) {
      return false;
    }
    return targetEmail.toLowerCase() == previous.toLowerCase();
  }

  String _cooldownMessage(bool isVi) => isVi
      ? 'Vui lòng đợi ${_resendCountdown}s trước khi gửi lại tới email này.'
      : 'Please wait ${_resendCountdown}s before resending to this email.';

  Future<void> _sendResetEmail() async {
    if (_isLoading || _didPop || (_isSent && _resendCountdown > 0)) {
      return;
    }
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final targetEmail = _resolveTargetEmail(isVi);
    if (targetEmail == null) {
      return;
    }
    if (_isOnCooldownFor(targetEmail)) {
      setState(() => _errorMessage = _cooldownMessage(isVi));
      return;
    }
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        targetEmail,
        redirectTo: accountAuthCallbackUrl(),
      );
      if (!mounted || _didPop) {
        return;
      }
      TextInput.finishAutofillContext();
      setState(() {
        _sentEmail = targetEmail;
        _isSent = true;
        _resendCountdown = 60;
      });
      _scheduleResendTimer();
    } on AuthException catch (error) {
      if (mounted && !_didPop) {
        setState(() => _errorMessage = _mapAuthError(error.message, isVi));
      }
    } catch (_) {
      if (mounted && !_didPop) {
        setState(() {
          _errorMessage = isVi
              ? 'Không thể gửi email khôi phục. Vui lòng thử lại.'
              : 'Could not send reset email. Please try again.';
        });
      }
    } finally {
      if (mounted && !_didPop) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openEmailApp() async {
    if (_isOpeningEmail || !mounted || _didPop) {
      return;
    }
    _isOpeningEmail = true;
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final rootOverlay = Overlay.maybeOf(context, rootOverlay: true);
    final noAppMessage = isVi
        ? 'Không tìm thấy ứng dụng email trên thiết bị. Hãy kiểm tra hộp thư trên trình duyệt.'
        : 'No email app found on this device. Check your inbox in a browser.';
    final uri = Uri(scheme: 'mailto');
    var opened = false;
    try {
      if (await canLaunchUrl(uri)) {
        opened = await launchUrl(uri);
      }
    } catch (_) {
      opened = false;
    } finally {
      _isOpeningEmail = false;
    }
    if (!opened && rootOverlay != null && rootOverlay.mounted) {
      KineticToast.showOnOverlay(
        rootOverlay,
        noAppMessage,
        variant: KineticToastVariant.info,
      );
    }
  }

  void _editEmail() {
    if (!mounted || _didPop || _isLoading) {
      return;
    }
    setState(() {
      _isSent = false;
      _errorMessage = null;
    });
  }

  void _popScreen() {
    if (!mounted || _didPop) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final isCurrent = route?.isCurrent ?? false;
    if (!navigator.mounted || !isCurrent || !navigator.canPop()) {
      return;
    }
    _didPop = true;
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    final colors = context.kinetic;
    final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
    final switchDuration = reduceMotion
        ? Duration.zero
        : KineticTokens.animSlow;

    return AuthAdaptiveShell(
      title: isVi ? 'Khôi phục mật khẩu' : 'Forgot password',
      subtitle: isVi
          ? 'Nhập email đã liên kết với Aetron để nhận đường dẫn đặt lại mật khẩu an toàn.'
          : 'Enter your linked email address to receive a secure password reset link.',
      centerContent: _isSent,
      scrollController: _scrollController,
      leadingAction: KineticGlassIconButton(
        size: KineticTokens.minTouchTarget,
        visualSize: KineticTokens.iconControlVisualSize,
        label: isVi ? 'Quay lại' : 'Back',
        icon: BladeIcon(
          BladeIconName.chevL,
          size: 18.0,
          color: colors.textPrimary,
          strokeWidth: 1.7,
        ),
        onPressed: _popScreen,
      ),
      child: AnimatedSwitcher(
        duration: switchDuration,
        child: _isSent
            ? ForgotPasswordSuccessView(
                key: const ValueKey('forgot_success_view'),
                sentEmail: _sentEmail ?? '',
                resendCountdown: _resendCountdown,
                isVi: isVi,
                isLoading: _isLoading,
                errorMessage: _errorMessage,
                onOpenEmailApp: _openEmailApp,
                onResend: _sendResetEmail,
                onEditEmail: _editEmail,
              )
            : ForgotPasswordInputView(
                key: const ValueKey('forgot_input_view'),
                formKey: _formKey,
                emailController: _emailController,
                emailFocusNode: _emailFocus,
                isVi: isVi,
                isLoading: _isLoading,
                errorMessage: _errorMessage,
                onSubmit: _sendResetEmail,
              ),
      ),
    );
  }
}
