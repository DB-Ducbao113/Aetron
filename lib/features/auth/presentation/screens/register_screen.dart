import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/username_auth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_adaptive_shell.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/register_form_card.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/register_success_view.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/privacy_policy_screen.dart';
import 'package:fitness_exercise_application/features/legal/presentation/screens/terms_of_service_screen.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_glass_icon_button.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();

  late final Listenable _meterListenable;
  bool _isLoading = false;
  bool _acceptedTerms = false;
  bool _termsError = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSuccessSent = false;
  bool _didNavigate = false;
  bool _didPop = false;
  String? _registeredUsername;
  String? _errorMessage;

  bool get _isVi => ref.read(appLanguageProvider) == AppLanguage.vi;

  bool get _isActive => mounted && !_didPop && !_didNavigate;

  @override
  void initState() {
    super.initState();
    _meterListenable = Listenable.merge([
      _usernameController,
      _passwordController,
    ]);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _replaceRoot(
    Widget screen, {
    required NavigatorState navigator,
    required ModalRoute<dynamic>? route,
  }) {
    if (!_isActive || !navigator.mounted || !(route?.isCurrent ?? false)) {
      return;
    }
    _didNavigate = true;
    TextInput.finishAutofillContext();
    navigator.pushAndRemoveUntil(
      buildKineticAdaptiveRoute<void>(navigator.context, (_) => screen),
      (_) => false,
    );
  }

  void _popScreen() {
    if (!mounted || _didPop || _didNavigate) {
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

  Future<bool> _tryAutoSignIn(
    GoTrueClient auth,
    String internalEmail,
    String password,
  ) async {
    try {
      final response = await auth.signInWithPassword(
        email: internalEmail,
        password: password,
      );
      return response.session != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _submitSignUp(
    String username,
    String password,
    NavigatorState navigator,
    ModalRoute<dynamic>? route,
  ) async {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession != null) {
      throw AuthException(
        _isVi
            ? 'Vui lòng đăng xuất tài khoản hiện tại trước khi tạo tài khoản mới.'
            : 'Sign out of the current account before creating a new one.',
      );
    }
    final internalEmail = internalEmailForUsername(username);
    final response = await auth.signUp(
      email: internalEmail,
      password: password,
      data: {'password_upgraded_v1': true, 'username': username},
    );
    if (!mounted || _didPop) {
      return;
    }
    if (response.user == null) {
      setState(() => _errorMessage = genericRegisterError(_isVi));
      return;
    }
    if (response.session != null) {
      _replaceRoot(const AuthWrapper(), navigator: navigator, route: route);
      return;
    }
    final signedIn = await _tryAutoSignIn(auth, internalEmail, password);
    if (!mounted || _didPop) {
      return;
    }
    if (signedIn) {
      _replaceRoot(const AuthWrapper(), navigator: navigator, route: route);
      return;
    }
    setState(() {
      _isSuccessSent = true;
      _registeredUsername = username;
      _isLoading = false;
    });
  }

  Future<void> _register() async {
    if (_isLoading || _didPop || _didNavigate) {
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (!_acceptedTerms) {
      setState(() {
        _termsError = true;
        _errorMessage = _isVi
            ? 'Vui lòng đồng ý với Điều khoản & Chính sách bảo mật.'
            : 'Please accept Terms of Service & Privacy Policy.';
      });
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final username = normalizeUsername(_usernameController.text);
    final password = _passwordController.text;
    setState(() {
      _isLoading = true;
      _termsError = false;
      _errorMessage = null;
    });
    try {
      await _submitSignUp(username, password, navigator, route);
    } on AuthException catch (error) {
      if (_isActive) {
        setState(
          () =>
              _errorMessage = mapRegisterAuthError(error.message, isVi: _isVi),
        );
      }
    } catch (error) {
      if (_isActive) {
        setState(
          () => _errorMessage = mapRegisterGenericError(error, isVi: _isVi),
        );
      }
    } finally {
      if (_isActive && !_isSuccessSent) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openLegal(Widget screen) {
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
    if (!_isActive || _isLoading || !isCurrent) {
      return;
    }
    Navigator.of(
      context,
    ).push(buildKineticAdaptiveRoute<void>(context, (_) => screen));
  }

  void _handleTermsChanged(bool value) {
    setState(() {
      _acceptedTerms = value;
      if (value) {
        _termsError = false;
        _errorMessage = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final colors = context.kinetic;

    return AuthAdaptiveShell(
      eyebrow: isVi ? 'Bắt đầu ngay hôm nay' : 'Start today',
      title: isVi
          ? 'Theo dõi hành trình fitness'
          : 'Track your fitness journey',
      centerContent: _isSuccessSent,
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
      child: _isSuccessSent
          ? RegisterSuccessView(
              username: _registeredUsername ?? '',
              isVi: isVi,
              onContinueToLogin: () => _replaceRoot(
                const LoginScreen(),
                navigator: Navigator.of(context),
                route: ModalRoute.of(context),
              ),
            )
          : RegisterFormCard(
              formKey: _formKey,
              usernameController: _usernameController,
              passwordController: _passwordController,
              confirmPasswordController: _confirmPasswordController,
              usernameFocus: _usernameFocus,
              passwordFocus: _passwordFocus,
              confirmFocus: _confirmFocus,
              meterListenable: _meterListenable,
              lang: currentLang,
              isLoading: _isLoading,
              acceptedTerms: _acceptedTerms,
              termsError: _termsError,
              obscurePassword: _obscurePassword,
              obscureConfirmPassword: _obscureConfirmPassword,
              errorMessage: _errorMessage,
              onTogglePassword: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              onToggleConfirmPassword: () => setState(
                () => _obscureConfirmPassword = !_obscureConfirmPassword,
              ),
              onTermsChanged: _handleTermsChanged,
              onOpenTerms: () => _openLegal(const TermsOfServiceScreen()),
              onOpenPrivacy: () => _openLegal(const PrivacyPolicyScreen()),
              onSubmit: _register,
              onSignIn: _popScreen,
            ),
    );
  }
}
