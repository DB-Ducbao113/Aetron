import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/helpers/account_auth_callback.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_recovery_parts.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> showProfileGoogleRecoverySheet(
  BuildContext context, {
  required AppLanguage currentLang,
}) {
  return showKineticGlassSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ProfileGoogleRecoverySheet(currentLang: currentLang),
  );
}

class ProfileGoogleRecoverySheet extends StatefulWidget {
  const ProfileGoogleRecoverySheet({
    super.key,
    this.currentLang = AppLanguage.en,
  });

  final AppLanguage currentLang;

  @override
  State<ProfileGoogleRecoverySheet> createState() =>
      _ProfileGoogleRecoverySheetState();
}

class _ProfileGoogleRecoverySheetState
    extends State<ProfileGoogleRecoverySheet> {
  StreamSubscription<AuthState>? _authSubscription;
  bool _isLinking = false;
  String? _errorMessage;
  String? _statusMessage;

  bool get _isVi => widget.currentLang == AppLanguage.vi;

  User? get _user => getSafeProfileUser();

  UserIdentity? get _googleIdentity {
    for (final identity in _user?.identities ?? const <UserIdentity>[]) {
      if (identity.provider == 'google') {
        return identity;
      }
    }
    return null;
  }

  bool get _isGoogleLinked => _googleIdentity != null;

  String? get _googleEmail {
    final identityEmail = _googleIdentity?.identityData?['email']?.toString();
    return identityEmail ?? _user?.email;
  }

  @override
  void initState() {
    super.initState();
    try {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen(_handleAuthChange);
    } catch (_) {}
  }

  Future<void> _handleAuthChange(AuthState _) async {
    try {
      await Supabase.instance.client.auth.getUser();
    } catch (_) {}
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    super.dispose();
  }

  void _applyLinkOutcome(bool opened) {
    if (!mounted) {
      return;
    }
    if (opened) {
      setState(() {
        _isLinking = false;
        _statusMessage = _isVi
            ? 'Hoàn tất đăng nhập Google trên trình duyệt, sau đó quay lại Aetron.'
            : 'Complete Google sign-in in your browser, then return to Aetron.';
      });
      return;
    }
    setState(() {
      _isLinking = false;
      _errorMessage = _isVi
          ? 'Không thể mở đăng nhập Google.'
          : 'Could not open Google sign-in.';
    });
  }

  void _applyLinkError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLinking = false;
      _errorMessage = message;
    });
  }

  Future<void> _linkGoogleGmail() async {
    if (_isLinking || _isGoogleLinked) {
      return;
    }
    final fallbackError = _isVi
        ? 'Không thể liên kết Google Gmail của bạn.'
        : 'Could not link your Google Gmail.';
    setState(() {
      _isLinking = true;
      _errorMessage = null;
      _statusMessage = null;
    });
    try {
      final opened = await Supabase.instance.client.auth.linkIdentity(
        OAuthProvider.google,
        redirectTo: accountAuthCallbackUrl(),
        scopes: 'email profile',
        queryParams: const {'prompt': 'select_account'},
      );
      _applyLinkOutcome(opened);
    } on AuthException catch (error) {
      _applyLinkError(sanitizeProfileAuthError(error.message, fallbackError));
    } catch (_) {
      _applyLinkError(fallbackError);
    }
  }

  String _resolveStatusLabel(bool linked) {
    if (!linked) {
      return _isVi ? 'Chưa liên kết Google Gmail' : 'No Google Gmail linked';
    }
    final fallbackAccount = _isVi ? 'Tài khoản Google' : 'Google account';
    final account = _googleEmail ?? fallbackAccount;
    return _isVi ? 'Đã liên kết: $account' : 'Linked: $account';
  }

  String _resolveDescription(bool linked) {
    if (linked) {
      return _isVi
          ? 'Bạn có thể khôi phục quyền truy cập bằng cách chọn Tiếp tục với Google ở màn hình đăng nhập Aetron.'
          : 'You can recover access by choosing Continue with Google on the Aetron sign-in screen.';
    }
    return _isVi
        ? 'Chọn tài khoản Gmail bạn muốn dùng để khôi phục tài khoản khi cần.'
        : 'Choose the Gmail account you want to use for account recovery.';
  }

  String _resolveButtonLabel(bool linked) {
    if (linked) {
      return _isVi ? 'Đã liên kết Google Gmail' : 'Google Gmail linked';
    }
    return _isVi ? 'Liên kết Google Gmail' : 'Link Google Gmail';
  }

  BorderSide _resolveSurfaceBorder(
    BuildContext context,
    KineticColors colors,
    bool highContrast,
  ) {
    return BorderSide(
      color: highContrast
          ? colors.borderControl
          : colors.glassInnerBorder(context),
      width: highContrast ? 1.2 : 0.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final linked = _isGoogleLinked;
    final title = _isVi
        ? 'Khôi phục qua Google Gmail'
        : 'Google Gmail recovery';

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: KineticTokens.radiusPartialSheet,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
      child: Builder(
        builder: (sheetContext) {
          final surfaceBorder = _resolveSurfaceBorder(
            sheetContext,
            colors,
            highContrast,
          );
          return SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: colors.glassInnerSurface(
                          sheetContext,
                          subtle: true,
                        ),
                        shape: KineticTokens.squircleBorder(
                          KineticTokens.radiusMD,
                          side: surfaceBorder,
                        ),
                      ),
                      child: const ProfileGoogleMark(size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.start,
                        style: KineticTypography.headlineMedium.copyWith(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ProfileGoogleStatusCard(
                  label: _resolveStatusLabel(linked),
                  linked: linked,
                  border: surfaceBorder,
                ),
                const SizedBox(height: 12),
                Text(
                  _resolveDescription(linked),
                  textAlign: TextAlign.start,
                  style: KineticTypography.bodySmall.copyWith(
                    color: colors.textSecondary,
                    height: 1.4,
                  ),
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  ProfileRecoveryBanner(message: _errorMessage!, isError: true),
                ],
                if (_statusMessage != null) ...[
                  const SizedBox(height: 12),
                  ProfileRecoveryBanner(
                    message: _statusMessage!,
                    isError: false,
                  ),
                ],
                const SizedBox(height: 20),
                KineticButton(
                  label: _resolveButtonLabel(linked),
                  variant: linked
                      ? KineticButtonVariant.secondary
                      : KineticButtonVariant.primary,
                  isLoading: _isLinking,
                  onPressed: linked || _isLinking ? null : _linkGoogleGmail,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
