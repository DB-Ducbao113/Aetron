import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_adaptive_shell.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/force_upgrade_actions.dart';
import 'package:fitness_exercise_application/features/auth/presentation/widgets/force_upgrade_form_card.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/services.dart' show TextInput;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ForcePasswordUpgradeScreen extends ConsumerStatefulWidget {
  const ForcePasswordUpgradeScreen({super.key, this.onUpgraded});

  final VoidCallback? onUpgraded;

  @override
  ConsumerState<ForcePasswordUpgradeScreen> createState() =>
      _ForcePasswordUpgradeScreenState();
}

class _ForcePasswordUpgradeScreenState
    extends ConsumerState<ForcePasswordUpgradeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _scrollController = ScrollController();

  bool _isLoading = false;
  bool _isSigningOut = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _didUpgradePassword = false;
  bool _didComplete = false;
  bool _didPop = false;
  String? _upgradedUserId;
  String? _errorMessage;

  bool get _isBusy => _isLoading || _isSigningOut;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ForceUpgradeContextSnapshot _captureSnapshot() => ForceUpgradeContextSnapshot(
    isVi: ref.read(appLanguageProvider) == AppLanguage.vi,
    navigator: Navigator.of(context),
    route: ModalRoute.of(context),
    overlay: Overlay.maybeOf(context, rootOverlay: true),
    container: ProviderScope.containerOf(context, listen: false),
  );

  void _setError(String message) {
    if (mounted && !_didPop) {
      setState(() => _errorMessage = message);
    }
  }

  void _reportFailure(
    ForceUpgradeContextSnapshot snap,
    String message,
    KineticToastVariant variant,
  ) {
    _setError(message);
    reportForceUpgradeToast(snap.overlay, message, variant);
  }

  void _navigateToAuthWrapper(ForceUpgradeContextSnapshot snap) {
    if (!mounted || _didPop) {
      return;
    }
    if (pushForceUpgradeAuthWrapper(snap.navigator, snap.route)) {
      _didPop = true;
    }
  }

  void _invokeOnUpgraded(VoidCallback callback) {
    if (!mounted || _didPop) {
      return;
    }
    _didPop = true;
    if (!invokeForceUpgradeCallback(callback)) {
      _didPop = false;
    }
  }

  Future<void> _logout() async {
    if (_isBusy || _didComplete || _didPop) {
      return;
    }
    final snap = _captureSnapshot();
    final failMessage = forceUpgradeLogoutFailedText(snap.isVi);
    final auth = safeForceUpgradeAuth();
    if (auth == null) {
      _reportFailure(snap, failMessage, KineticToastVariant.error);
      return;
    }
    final initialUserId = auth.currentUser?.id;
    setState(() {
      _isSigningOut = true;
      _errorMessage = null;
    });
    try {
      final ok = await performForceUpgradeSignOut(auth, 'signOut failed');
      if (!ok || auth.currentUser != null) {
        _reportFailure(snap, failMessage, KineticToastVariant.error);
        return;
      }
      clearForceUpgradeAccountState(snap.container, userId: initialUserId);
      _navigateToAuthWrapper(snap);
    } finally {
      if (mounted && !_didPop) {
        setState(() => _isSigningOut = false);
      }
    }
  }

  Future<bool> _signOutUpgradedUser(
    GoTrueClient auth,
    ForceUpgradeContextSnapshot snap,
  ) async {
    final ok = await performForceUpgradeSignOut(
      auth,
      'post-upgrade signOut failed',
    );
    if (!ok || auth.currentUser != null) {
      _reportFailure(
        snap,
        forceUpgradePostSignOutFailedText(snap.isVi),
        KineticToastVariant.warning,
      );
      return false;
    }
    return true;
  }

  void _completeAfterSignOut(ForceUpgradeContextSnapshot snap, String? userId) {
    clearForceUpgradeAccountState(snap.container, userId: userId);
    _didComplete = true;
    reportForceUpgradeToast(
      snap.overlay,
      forceUpgradeSuccessText(snap.isVi),
      KineticToastVariant.success,
    );
    final callback = widget.onUpgraded;
    if (callback != null) {
      _invokeOnUpgraded(callback);
      return;
    }
    if (mounted) {
      _navigateToAuthWrapper(snap);
    }
  }

  Future<void> _finishUpgrade(
    GoTrueClient auth,
    ForceUpgradeContextSnapshot snap,
    String? initialUserId,
  ) async {
    final postUserId = auth.currentUser?.id;
    if (postUserId != null && postUserId != initialUserId) {
      return;
    }
    TextInput.finishAutofillContext();
    if (postUserId != null && !await _signOutUpgradedUser(auth, snap)) {
      return;
    }
    _completeAfterSignOut(snap, initialUserId);
  }

  Future<void> _withLoading(Future<void> Function() task) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await task();
    } finally {
      if (mounted && !_didPop) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _runPasswordUpdate(
    GoTrueClient auth,
    ForceUpgradeContextSnapshot snap,
    String initialUserId,
    String nextPassword,
  ) async {
    final fallback = forceUpgradeGenericErrorText(snap.isVi);
    try {
      await auth.updateUser(
        UserAttributes(
          password: nextPassword,
          data: {'password_upgraded_v1': true},
        ),
      );
      _didUpgradePassword = true;
      _upgradedUserId = initialUserId;
      await _finishUpgrade(auth, snap, initialUserId);
    } on AuthException catch (error) {
      _setError(
        mapPasswordUpdateAuthError(
          error.message,
          isVi: snap.isVi,
          fallback: fallback,
        ),
      );
    } catch (error) {
      logForceUpgradeError('update', error);
      _setError(fallback);
    }
  }

  Future<void> _updatePassword() async {
    if (_isBusy || _didComplete || _didPop) {
      return;
    }
    final snap = _captureSnapshot();
    final auth = safeForceUpgradeAuth();
    if (_didUpgradePassword) {
      if (auth == null) {
        _setError(forceUpgradeSessionExpiredText(snap.isVi));
        return;
      }
      await _withLoading(() => _finishUpgrade(auth, snap, _upgradedUserId));
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final session = auth?.currentSession;
    final initialUserId = auth?.currentUser?.id ?? session?.user.id;
    if (auth == null || session == null || initialUserId == null) {
      _setError(forceUpgradeSessionExpiredText(snap.isVi));
      return;
    }
    final nextPassword = _passwordController.text;
    await _withLoading(
      () => _runPasswordUpdate(auth, snap, initialUserId, nextPassword),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentLang = ref.watch(appLanguageProvider);
    final isVi = currentLang == AppLanguage.vi;
    final username = resolveForceUpgradeUsername(safeForceUpgradeAuth());

    return AuthAdaptiveShell(
      eyebrow: isVi ? 'Bảo mật tài khoản' : 'Account security',
      title: resolveForceUpgradeTitle(currentLang, isVi),
      leadingAction: ForceUpgradeLogoutAction(
        isVi: isVi,
        enabled: !_isBusy && !_didComplete,
        onLogout: _logout,
      ),
      scrollController: _scrollController,
      child: ForceUpgradeFormCard(
        formKey: _formKey,
        passwordController: _passwordController,
        confirmPasswordController: _confirmPasswordController,
        passwordFocus: _passwordFocus,
        confirmFocus: _confirmFocus,
        lang: currentLang,
        username: username,
        isLoading: _isLoading,
        isBusy: _isBusy,
        didComplete: _didComplete,
        obscurePassword: _obscurePassword,
        obscureConfirmPassword: _obscureConfirmPassword,
        errorMessage: _errorMessage,
        onTogglePassword: () =>
            setState(() => _obscurePassword = !_obscurePassword),
        onToggleConfirmPassword: () =>
            setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
        onSubmit: _updatePassword,
      ),
    );
  }
}
