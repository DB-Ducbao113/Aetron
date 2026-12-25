import 'dart:async';

import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/google_oauth.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/username_auth.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/register_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_adaptive_shell.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/login_form_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.initialErrorMessage,
    this.hostedByAuthWrapper = false,
  });

  final String? initialErrorMessage;
  final bool hostedByAuthWrapper;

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
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _scrollController = ScrollController();
  final _formKey = GlobalKey<FormState>();

  StreamSubscription<AuthState>? _authSubscription;
  Timer? _resumeResetTimer;
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _googleInFlight = false;
  bool _obscurePassword = true;
  bool _didNavigate = false;
  bool _didPop = false;
  String? _errorMessage;

  bool get _isBusy => _isLoading || _isGoogleLoading || _googleInFlight;

  bool get _isVi => ref.read(appLanguageProvider) == AppLanguage.vi;

  bool get _isActive => mounted && !_didPop && !_didNavigate;

  String? _resolveInitialError() =>
      mapInitialLoginError(widget.initialErrorMessage, isVi: _isVi);

  @override
  void initState() {
    super.initState();
    _errorMessage = _resolveInitialError();
    WidgetsBinding.instance.addObserver(this);
    _attachAuthListener();
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialErrorMessage != oldWidget.initialErrorMessage) {
      _errorMessage = _resolveInitialError();
    }
  }

  void _attachAuthListener() {
    try {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen(_handleAuthStateChange);
    } catch (_) {
      _authSubscription = null;
    }
  }

  void _handlePasswordRecovery(NavigatorState navigator) {
    if (widget.hostedByAuthWrapper) {
      return;
    }
    if (!navigator.mounted) {
      return;
    }
    _didNavigate = true;
    navigator.pushReplacement(
      buildKineticAdaptiveRoute<void>(
        navigator.context,
        (_) => ResetPasswordScreen(
          onPasswordUpdated: () {
            if (navigator.mounted) {
              navigator.pushNamedAndRemoveUntil<void>(
                AppRouteNames.auth,
                (_) => false,
              );
            }
          },
        ),
      ),
    );
  }

  void _handleAuthStateChange(AuthState data) {
    if (data.event == AuthChangeEvent.signedOut || !_isActive) {
      return;
    }
    final route = ModalRoute.of(context);
    if (!(route?.isCurrent ?? false)) {
      return;
    }
    final session =
        data.session ?? Supabase.instance.client.auth.currentSession;
    if (session == null) {
      return;
    }
    final navigator = Navigator.of(context);
    if (data.event == AuthChangeEvent.passwordRecovery) {
      _handlePasswordRecovery(navigator);
      return;
    }
    setState(() {
      _isGoogleLoading = false;
      _isLoading = false;
    });
    _navigateAfterAuth(session.user.id, navigator: navigator, route: route);
  }

  void _navigateAfterAuth(
    String userId, {
    required NavigatorState navigator,
    required ModalRoute<dynamic>? route,
  }) {
    if (!_isActive || !navigator.mounted || !(route?.isCurrent ?? false)) {
      return;
    }
    _didNavigate = true;
    TextInput.finishAutofillContext();
    unawaited(ref.read(appBootstrapServiceProvider).hydrateUser(userId));
    if (navigator.canPop()) {
      _didPop = true;
      navigator.pop();
      return;
    }
    navigator.pushReplacementNamed<void, void>(AppRouteNames.auth);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    _resumeResetTimer?.cancel();
    _resumeResetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!_isActive || _googleInFlight || !_isGoogleLoading) {
        return;
      }
      try {
        if (Supabase.instance.client.auth.currentSession == null) {
          setState(() => _isGoogleLoading = false);
        }
      } catch (_) {
        setState(() => _isGoogleLoading = false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resumeResetTimer?.cancel();
    _authSubscription?.cancel();
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isBusy || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final username = normalizeUsername(_usernameController.text);
      final internalEmail = internalEmailForUsername(username);
      final response = await Supabase.instance.client.auth.signInWithPassword(
        email: internalEmail,
        password: _passwordController.text,
      );
      final user = response.user;
      if (user != null) {
        _navigateAfterAuth(user.id, navigator: navigator, route: route);
      }
    } on AuthException catch (error) {
      if (_isActive) {
        setState(
          () => _errorMessage = mapLoginAuthError(error.message, isVi: _isVi),
        );
      }
    } catch (error) {
      if (_isActive) {
        setState(
          () => _errorMessage = localizedAuthFailure(
            error.toString(),
            isVi: _isVi,
            fallback: genericSignInError(_isVi),
          ),
        );
      }
    } finally {
      if (_isActive) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    if (_isBusy) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    _googleInFlight = true;
    setState(() {
      _isGoogleLoading = true;
      _errorMessage = null;
    });
    try {
      final success = await startGoogleOAuthSignIn();
      if (success) {
        final user = Supabase.instance.client.auth.currentUser;
        if (user != null) {
          _navigateAfterAuth(user.id, navigator: navigator, route: route);
        }
      }
    } on AuthException catch (error) {
      if (_isActive) {
        setState(() {
          _errorMessage = localizedAuthFailure(
            error.message,
            isVi: _isVi,
            fallback: googleSignInError(_isVi),
          );
        });
      }
    } catch (error) {
      if (_isActive) {
        setState(
          () => _errorMessage = localizedAuthFailure(
            error.toString(),
            isVi: _isVi,
            fallback: googleSignInError(_isVi),
          ),
        );
      }
    } finally {
      _googleInFlight = false;
      if (_isActive) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  void _openRoute(Widget screen) {
    final route = ModalRoute.of(context);
    if (!mounted || _didPop || _didNavigate || _isBusy) {
      return;
    }
    if (!(route?.isCurrent ?? false)) {
      return;
    }
    Navigator.of(
      context,
    ).push(buildKineticAdaptiveRoute<void>(context, (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final isVi = ref.watch(appLanguageProvider) == AppLanguage.vi;
    return AuthAdaptiveShell(
      eyebrow: isVi ? 'Hành trình của bạn' : 'Your journey',
      title: isVi ? 'Sẵn sàng tiếp tục?' : 'Ready to continue?',
      centerContent: true,
      scrollController: _scrollController,
      child: LoginFormCard(
        formKey: _formKey,
        usernameController: _usernameController,
        passwordController: _passwordController,
        usernameFocus: _usernameFocus,
        passwordFocus: _passwordFocus,
        isVi: isVi,
        isLoading: _isLoading,
        isGoogleLoading: _isGoogleLoading,
        obscurePassword: _obscurePassword,
        errorMessage: _errorMessage,
        onTogglePassword: () =>
            setState(() => _obscurePassword = !_obscurePassword),
        onSubmit: _login,
        onGoogleSignIn: _loginWithGoogle,
        onForgotPassword: () => _openRoute(const ForgotPasswordScreen()),
        onCreateAccount: () => _openRoute(const RegisterScreen()),
      ),
    );
  }
}
