import 'dart:async';

import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/shell/presentation/widgets/aetron_bottom_bar.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logo_paths.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/google_oauth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/username_auth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/register_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_language_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends ConsumerStatefulWidget {
  final String? initialErrorMessage;
  const LoginScreen({super.key, this.initialErrorMessage});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with WidgetsBindingObserver {
  final _usernameController = TextEditingController(
    text: kFieldBenchmarkMode
        ? normalizeUsername(
            const String.fromEnvironment('AETRON_FIELD_USERNAME'),
          )
        : '',
  );
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  StreamSubscription<AuthState>? _authSubscription;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _errorMessage = widget.initialErrorMessage;
    WidgetsBinding.instance.addObserver(this);

    try {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen((data) {
            final session =
                data.session ?? Supabase.instance.client.auth.currentSession;
            if (session != null && mounted) {
              setState(() {
                _isGoogleLoading = false;
                _isLoading = false;
              });
              unawaited(
                ref
                    .read(appBootstrapServiceProvider)
                    .hydrateUser(session.user.id),
              );
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const AuthWrapper()),
                );
              }
            }
          });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        try {
          if (Supabase.instance.client.auth.currentSession == null &&
              _isGoogleLoading) {
            setState(() {
              _isGoogleLoading = false;
            });
          }
        } catch (_) {}
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authClient = Supabase.instance.client.auth;
      final username = normalizeUsername(_usernameController.text);
      final internalEmail = internalEmailForUsername(username);

      final response = await authClient.signInWithPassword(
        email: internalEmail,
        password: _passwordController.text,
      );

      if (response.user != null && mounted) {
        unawaited(
          ref.read(appBootstrapServiceProvider).hydrateUser(response.user!.id),
        );
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const AuthWrapper()),
          );
        }
      }
    } on AuthException catch (e) {
      final currentLang = ref.read(appLanguageProvider);
      final isVi = currentLang == AppLanguage.vi;
      final lower = e.message.toLowerCase();
      String msg = e.message;
      if (lower.contains('invalid login credentials')) {
        msg = isVi
            ? 'Tên đăng nhập hoặc mật khẩu không chính xác.'
            : 'Invalid username or password.';
      } else if (lower.contains('email not confirmed')) {
        msg = isVi
            ? 'Tài khoản chưa được kích hoạt.'
            : 'Email address has not been confirmed.';
      }
      setState(() => _errorMessage = msg);
    } catch (e) {
      final currentLang = ref.read(appLanguageProvider);
      final isVi = currentLang == AppLanguage.vi;
      setState(
        () => _errorMessage = isVi
            ? 'Không thể đăng nhập lúc này. Vui lòng kiểm tra lại thông tin.'
            : 'Could not sign in right now. Please check your credentials.',
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithGoogle() async {
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });
    try {
      final success = await startGoogleOAuthSignIn();
      if (!success && mounted) {
        setState(() => _isGoogleLoading = false);
      }
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _isGoogleLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        final currentLang = ref.read(appLanguageProvider);
        final isVi = currentLang == AppLanguage.vi;
        setState(() {
          _errorMessage = isVi
              ? 'Đăng nhập Google không thành công. Vui lòng thử lại.'
              : 'Google Sign-In could not be completed. Please try again.';
          _isGoogleLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final topPad = MediaQuery.of(context).padding.top;
    final colors = context.kinetic;

    final hPad = AetronBottomBar.horizontalPagePaddingOf(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: colors.background,
      body: KineticGlasslineScaffoldBody(
        showBottomScrim: false,
        child: Column(
          children: [
            // ── Flat header (V5): real logo + hero title/subtitle ─────────
            Padding(
              padding: EdgeInsets.fromLTRB(hPad, topPad + 16, hPad, 12),
              child: Row(
                children: [
                  const AetronBrandMark(size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isVi ? 'Hành trình của bạn' : 'Your journey',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                            letterSpacing: 0.05 * 10,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (MediaQuery.textScalerOf(context).scale(14) > 21)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              isVi
                                  ? 'Sẵn sàng tiếp tục?'
                                  : 'Ready to continue?',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                                letterSpacing: -0.015 * 20,
                              ),
                            ),
                          )
                        else
                          Text(
                            isVi ? 'Sẵn sàng tiếp tục?' : 'Ready to continue?',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                              letterSpacing: -0.015 * 20,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const AuthLanguageToggle(),
                ],
              ),
            ),
            Divider(height: 1, thickness: 1, color: colors.borderSubtle),

            // ── Centered Scrollable Body ──────────────────────────────────────
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  const topGap = 16.0;
                  final bottomGap = bottomInset + 24.0;
                  final minBodyHeight =
                      (constraints.maxHeight - topGap - bottomGap).clamp(
                        0.0,
                        double.infinity,
                      );

                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.fromLTRB(hPad, topGap, hPad, bottomGap),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: minBodyHeight),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                KineticCard(
                                  useLiquidGlass: true,
                                  borderRadius: 21,
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    22,
                                    20,
                                    22,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      // ── Username field ──────────────────────────────────────
                                      _SectionLabel(
                                        isVi ? 'Tên đăng nhập' : 'Username',
                                      ),
                                      const SizedBox(height: 6),
                                      _StitchTextField(
                                        controller: _usernameController,
                                        hintText: isVi
                                            ? 'Nhập tên đăng nhập'
                                            : 'Enter your username',
                                        prefixIcon: BladeIconName.user,
                                        validator: (value) =>
                                            validateUsername(value, isVi: isVi),
                                      ),
                                      const SizedBox(height: 16),

                                      // ── Password field ──────────────────────────────────────
                                      _SectionLabel(
                                        isVi ? 'Mật khẩu' : 'Password',
                                      ),
                                      const SizedBox(height: 6),
                                      _StitchTextField(
                                        controller: _passwordController,
                                        hintText: isVi
                                            ? 'Nhập mật khẩu của bạn'
                                            : 'Enter your password',
                                        prefixIcon: BladeIconName.lock,
                                        obscureText: _obscurePassword,
                                        suffixIcon: IconButton(
                                          onPressed: () => setState(
                                            () => _obscurePassword =
                                                !_obscurePassword,
                                          ),
                                          icon: BladeIcon(
                                            BladeIconName.eye,
                                            color: colors.primary.withValues(
                                              alpha: 0.7,
                                            ),
                                            size: 20,
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return isVi
                                                ? 'Vui lòng nhập mật khẩu'
                                                : 'Enter your password';
                                          }
                                          if (value.length < 6) {
                                            return isVi
                                                ? 'Tối thiểu 6 ký tự'
                                                : 'Minimum 6 characters';
                                          }
                                          return null;
                                        },
                                      ),

                                      // ── Forgot password ─────────────────────────────────────
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const ForgotPasswordScreen(),
                                              ),
                                            );
                                          },
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 8,
                                            ),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                          ),
                                          child: Text(
                                            isVi
                                                ? 'Quên mật khẩu?'
                                                : 'Forgot password?',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: colors.primary,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // ── Error message ───────────────────────────────────────
                                      if (_errorMessage != null) ...[
                                        const SizedBox(height: 8),
                                        _ErrorMessage(_errorMessage!),
                                      ],
                                      const SizedBox(height: 20),

                                      // ── Primary CTA (stitch: bg-[#A8DCE7] text-[#09181c] pill) ─
                                      _PrimaryButton(
                                        label: isVi ? 'Đăng nhập' : 'Sign in',
                                        isLoading: _isLoading,
                                        disabled: _isGoogleLoading,
                                        onPressed: _login,
                                      ),
                                      const SizedBox(height: 20),

                                      // ── Divider ─────────────────────────────────────────────
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Divider(
                                              color: colors.borderSubtle,
                                            ),
                                          ),
                                          Flexible(
                                            flex: 4,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                  ),
                                              child: Text(
                                                isVi
                                                    ? 'Hoặc tiếp tục với'
                                                    : 'Or continue with',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.textMuted,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Divider(
                                              color: colors.borderSubtle,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),

                                      // ── Google button ───────────────────────────────────────
                                      _GoogleButton(
                                        label: isVi
                                            ? 'Tiếp tục với Google'
                                            : 'Continue with Google',
                                        isLoading: _isGoogleLoading,
                                        disabled: _isLoading,
                                        onPressed: _loginWithGoogle,
                                      ),
                                      const SizedBox(height: 28),

                                      // ── Sign up link ────────────────────────────────────────
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        runSpacing: 4,
                                        children: [
                                          Text(
                                            isVi
                                                ? 'Chưa có tài khoản? '
                                                : "Don't have an account? ",
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: colors.textMuted,
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      const RegisterScreen(),
                                                ),
                                              );
                                            },
                                            child: Text(
                                              isVi
                                                  ? 'Tạo tài khoản'
                                                  : 'Create account',
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: colors.primary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared design components (stitch-aligned)
// ─────────────────────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: colors.textMuted,
        letterSpacing: 0.03 * 10,
      ),
    );
  }
}

class _StitchTextField extends StatelessWidget {
  const _StitchTextField({
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
  });

  final TextEditingController controller;
  final String hintText;
  final BladeIconName prefixIcon;
  final bool obscureText;
  final Widget? suffixIcon;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: colors.textPrimary,
      ),
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        hintMaxLines: MediaQuery.textScalerOf(context).scale(14) > 21 ? 4 : 1,
        hintStyle: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colors.textMuted,
        ),
        filled: true,
        fillColor: colors.background,
        prefixIcon: BladeIcon(prefixIcon, color: colors.textMuted, size: 18),
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.error, width: 1.5),
        ),
      ),
    );
  }
}

/// Primary action button — V4: delegates to the DS KineticButton
/// (flat pill, buttonHeightPrimary).
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return KineticButton(
      label: label,
      isLoading: isLoading,
      height: KineticTokens.buttonHeightPrimary,
      onPressed: (isLoading || disabled) ? null : onPressed,
    );
  }
}

/// Google sign-in button — dark surface, border outline-variant
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({
    required this.label,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return GestureDetector(
      onTap: (isLoading || disabled) ? null : onPressed,
      child: KineticTouchFinish(
        radius: 999,
        enabled: !isLoading && !disabled,
        child: Container(
          height: MediaQuery.textScalerOf(context).scale(14) > 21
              ? null
              : KineticTokens.buttonHeightPrimary,
          constraints: const BoxConstraints(
            minHeight: KineticTokens.buttonHeightPrimary,
          ),
          decoration: BoxDecoration(
            color: colors.surface2,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.borderStrong, width: 1),
          ),
          child: isLoading
              ? Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      color: colors.primary,
                      strokeWidth: 2,
                    ),
                  ),
                )
              : Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: MediaQuery.textScalerOf(context).scale(14) > 21
                        ? 12
                        : 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/GoogleLogo.jpg',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.g_mobiledata,
                              color: colors.primary,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          label,
                          maxLines:
                              MediaQuery.textScalerOf(context).scale(14) > 21
                              ? null
                              : 1,
                          overflow:
                              MediaQuery.textScalerOf(context).scale(14) > 21
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textPrimary,
                          ),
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

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline_rounded, color: colors.error, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: 12,
                color: colors.error.withValues(alpha: 0.9),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
