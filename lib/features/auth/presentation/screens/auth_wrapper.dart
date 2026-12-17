import 'dart:async';

import 'package:fitness_exercise_application/app/notification_navigation.dart';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/auth_wrapper_helpers.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/force_password_upgrade_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/startup_globe_gate.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_wrapper_error_view.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_wrapper_loading_view.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/shell/presentation/screens/main_shell.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_globe_orbit_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/features/onboarding/data/welcome_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthWrapper extends ConsumerStatefulWidget {
  const AuthWrapper({super.key});

  @override
  ConsumerState<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends ConsumerState<AuthWrapper> {
  late final StreamSubscription<AuthState> _authSubscription;
  late Future<bool> _prefsFuture;
  Session? _latestSession;
  Object? _latestAuthError;
  bool _explicitSignedOut = false;
  bool _isCompletingWelcome = false;
  bool _isPasswordRecovery = false;
  bool _isRetrying = false;
  bool _isSigningOut = false;
  bool _passwordRecoveryCompleted = false;
  bool _requiresAccountReset = false;
  String? _activeUserId;
  bool _showingWelcomeGlobe = false;
  bool? _welcomeSeen;
  final _startupLogoGate = StartupGlobeGate();
  final _startupGlobeGate = StartupGlobeGate();

  @override
  void initState() {
    super.initState();
    final auth = Supabase.instance.client.auth;
    _latestSession = auth.currentSession;
    _prefsFuture = _loadPrefs();
    _authSubscription = auth.onAuthStateChange.listen(
      _handleAuthEvent,
      onError: _handleAuthError,
    );
  }

  @override
  void dispose() {
    unawaited(_authSubscription.cancel());
    super.dispose();
  }

  Future<bool> _loadPrefs() =>
      ref.read(welcomePreferenceStoreProvider).wasSeen();

  void _handleAuthEvent(AuthState authState) {
    if (!mounted) return;
    final event = authState.event;
    final previousOwner = _latestSession?.user.id ?? _activeUserId;
    final nextOwner = event == AuthChangeEvent.signedOut
        ? null
        : authState.session?.user.id;
    if (previousOwner != null && previousOwner != nextOwner) {
      closeAuthPrivateRoutes();
      invalidateAuthAccountProviders(ref, previousUserId: previousOwner);
    }
    _latestAuthError = null;
    if (event == AuthChangeEvent.passwordRecovery &&
        !_passwordRecoveryCompleted) {
      _isPasswordRecovery = true;
    }
    if (event == AuthChangeEvent.signedOut) {
      ref.read(pendingNotificationDestinationProvider.notifier).state = null;
      _isPasswordRecovery = false;
      _passwordRecoveryCompleted = false;
      _requiresAccountReset = true;
      _explicitSignedOut = true;
      _latestSession = null;
    } else {
      _explicitSignedOut = false;
      _latestSession = authState.session;
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _handleAuthError(Object error, StackTrace stackTrace) {
    _latestAuthError = error;
    logAuthWrapperError('auth stream error', error);
    if (mounted) {
      setState(() {});
    }
  }

  void _resetAccountScopedState({String? previousUserId}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        invalidateAuthAccountProviders(ref, previousUserId: previousUserId);
      }
    });
  }

  void _syncActiveUser(String userId) {
    if (_activeUserId == userId) {
      return;
    }
    final previousUserId = _activeUserId;
    final shouldReset = previousUserId != null || _requiresAccountReset;
    _activeUserId = userId;
    _requiresAccountReset = false;
    _prefsFuture = _loadPrefs();
    _showingWelcomeGlobe = false;
    _isCompletingWelcome = false;
    _welcomeSeen = null;
    if (shouldReset) {
      _resetAccountScopedState(previousUserId: previousUserId);
    }
    unawaited(hydrateAuthUser(ref, userId));
  }

  Future<void> _completeWelcome(String userId) async {
    if (_isCompletingWelcome) {
      return;
    }
    _isCompletingWelcome = true;
    try {
      try {
        await ref.read(welcomePreferenceStoreProvider).markSeen();
      } catch (error) {
        logAuthWrapperError('welcome pref error', error);
      }
    } finally {
      _isCompletingWelcome = false;
    }
    if (mounted && _activeUserId == userId) {
      setState(() => _showingWelcomeGlobe = true);
    }
  }

  Future<void> _retryProfileLoad(String userId) async {
    if (_isRetrying || _isSigningOut) {
      return;
    }
    setState(() => _isRetrying = true);
    try {
      await refreshAuthProfileWithTimeout(ref, userId);
    } catch (error) {
      logAuthWrapperError('retryProfileLoad error', error);
    } finally {
      if (mounted) {
        setState(() => _isRetrying = false);
      }
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final isVi = ref.read(appLanguageProvider) == AppLanguage.vi;
    final previousUserId =
        _activeUserId ?? Supabase.instance.client.auth.currentUser?.id;
    setState(() => _isSigningOut = true);
    try {
      await Supabase.instance.client.auth.signOut();
      if (mounted) {
        _clearLocalAccountStateSync(previousUserId);
      }
      navigateToAuthLogin(navigator, route);
    } catch (error) {
      logAuthWrapperError('signOut error', error);
      showAuthSignOutErrorToast(overlay, isVi);
    } finally {
      if (mounted) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  void _clearAccountFlags({required bool signedOut}) {
    _activeUserId = null;
    _welcomeSeen = null;
    _showingWelcomeGlobe = false;
    _isCompletingWelcome = false;
    _isPasswordRecovery = false;
    _passwordRecoveryCompleted = false;
    if (signedOut) {
      _requiresAccountReset = true;
      _explicitSignedOut = true;
      _latestSession = null;
    }
  }

  void _clearLocalAccountStateSync(String? previousUserId) {
    _clearAccountFlags(signedOut: true);
    invalidateAuthAccountProviders(ref, previousUserId: previousUserId);
  }

  void _completeGate(StartupGlobeGate gate) {
    if (mounted) {
      setState(gate.complete);
    }
  }

  void _handlePasswordUpdated() {
    if (!mounted) {
      return;
    }
    setState(() {
      _isPasswordRecovery = false;
      _passwordRecoveryCompleted = true;
    });
  }

  void _handleWelcomeGlobeComplete(String userId) {
    if (!mounted || _activeUserId != userId) {
      return;
    }
    setState(() {
      _showingWelcomeGlobe = false;
      _welcomeSeen = true;
    });
  }

  Session? _resolveCurrentSession() => _explicitSignedOut
      ? null
      : _latestSession ?? Supabase.instance.client.auth.currentSession;

  Widget _buildOnboardingOrSetup(String userId, bool isVi) =>
      AuthWrapperOnboardingView(
        isVi: isVi,
        showingWelcomeGlobe: _showingWelcomeGlobe,
        welcomeSeen: _welcomeSeen,
        prefsFuture: _prefsFuture,
        onGlobeComplete: () => _handleWelcomeGlobeComplete(userId),
        onWelcomeNext: () => _completeWelcome(userId),
      );

  Widget _buildSignedOut(bool isVi) {
    if (_activeUserId != null) {
      _requiresAccountReset = true;
      _resetAccountScopedState(previousUserId: _activeUserId);
    }
    _clearAccountFlags(signedOut: false);
    return LoginScreen(
      hostedByAuthWrapper: true,
      initialErrorMessage: resolveAuthLoginError(_latestAuthError, isVi),
    );
  }

  Widget _buildSignedIn(
    Session session,
    bool isVi, {
    AsyncValue<bool>? preloadedHasProfile,
  }) {
    if (!isAuthPasswordUpgraded(session)) {
      return const ForcePasswordUpgradeScreen();
    }
    final userId = session.user.id;
    _syncActiveUser(userId);
    final AsyncValue<bool> profileAsync =
        preloadedHasProfile ?? ref.watch(hasUserProfileProvider(userId));
    return profileAsync.when(
      data: (hasProfile) {
        if (!hasProfile) return _buildOnboardingOrSetup(userId, isVi);
        if (ref.read(pendingNotificationDestinationProvider) != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                _resolveCurrentSession()?.user.id != userId ||
                _isPasswordRecovery) {
              return;
            }
            consumePendingNotificationDestination(
              ProviderScope.containerOf(context, listen: false),
            );
          });
        }
        return const MainShell();
      },
      loading: () => AetronGlobeOrbitScreen(
        key: const ValueKey('startup-globe-orbit'),
        customTitle: 'Aetron',
        customSubtitle: AuthWrapperStartupView.loadingDataSubtitle(isVi: isVi),
      ),
      error: (error, _) {
        logAuthWrapperError('hasProfile error', error);
        return AuthWrapperErrorView(
          isVi: isVi,
          isRetrying: _isRetrying,
          isSigningOut: _isSigningOut,
          onRetry: () => _retryProfileLoad(userId),
          onSignOut: _handleSignOut,
        );
      },
    );
  }

  Widget _buildAuthState(bool isVi) {
    if (kDebugBypassAuth) {
      return const MainShell();
    }
    final session = _resolveCurrentSession();
    final canPreloadSession =
        session != null &&
        !_isPasswordRecovery &&
        isAuthPasswordUpgraded(session);
    AsyncValue<bool>? hasProfileAsync;
    if (canPreloadSession) {
      final userId = session.user.id;
      // Pre-hydrate profile status, user bootstrap data, and workouts in
      // parallel with startup splash so Home is ready without a second globe.
      _syncActiveUser(userId);
      ref.listen<AsyncValue<List<WorkoutSession>>>(
        workoutListProvider,
        (_, _) {},
      );
      hasProfileAsync = ref.watch(hasUserProfileProvider(userId));
    }
    final startupAnimating =
        _startupLogoGate.shouldShow || _startupGlobeGate.shouldShow;
    final waitingForUserData =
        !startupAnimating &&
        !_isRetrying &&
        hasProfileAsync != null &&
        hasProfileAsync.isLoading &&
        !hasProfileAsync.hasError;
    if (startupAnimating || waitingForUserData) {
      return AuthWrapperStartupView(
        showLogo: _startupLogoGate.shouldShow,
        isVi: isVi,
        waitingForUserData: waitingForUserData,
        onLogoComplete: () => _completeGate(_startupLogoGate),
        onGlobeComplete: () => _completeGate(_startupGlobeGate),
      );
    }
    if (session == null) {
      return _buildSignedOut(isVi);
    }
    if (_isPasswordRecovery) {
      return ResetPasswordScreen(onPasswordUpdated: _handlePasswordUpdated);
    }
    return _buildSignedIn(session, isVi, preloadedHasProfile: hasProfileAsync);
  }

  @override
  Widget build(BuildContext context) =>
      _buildAuthState(ref.watch(appLanguageProvider) == AppLanguage.vi);
}
