import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ForceUpgradeContextSnapshot {
  const ForceUpgradeContextSnapshot({
    required this.isVi,
    required this.navigator,
    required this.route,
    required this.overlay,
    required this.container,
  });

  final bool isVi;
  final NavigatorState navigator;
  final ModalRoute<dynamic>? route;
  final OverlayState? overlay;
  final ProviderContainer container;
}

void logForceUpgradeError(String tag, Object error) {
  if (kDebugMode) {
    debugPrint('[ForcePasswordUpgrade] $tag: ${error.runtimeType}');
  }
}

GoTrueClient? safeForceUpgradeAuth() {
  try {
    return Supabase.instance.client.auth;
  } catch (_) {
    return null;
  }
}

String? resolveForceUpgradeUsername(GoTrueClient? auth) {
  final user = auth?.currentUser;
  final rawUsername = user?.userMetadata?['username'];
  final metaUsername = rawUsername is String ? rawUsername.trim() : null;
  if (metaUsername != null && metaUsername.isNotEmpty) {
    return metaUsername;
  }
  return user?.email?.split('@').first;
}

Future<bool> performForceUpgradeSignOut(
  GoTrueClient auth,
  String logTag,
) async {
  try {
    await auth.signOut();
    return auth.currentUser == null;
  } catch (error) {
    logForceUpgradeError(logTag, error);
    return false;
  }
}

void clearForceUpgradeAccountState(
  ProviderContainer container, {
  String? userId,
}) {
  try {
    container.invalidate(workoutListProvider);
    container.invalidate(userGoalProvider);
    container.invalidate(avatarUploadProvider);
    if (userId != null) {
      container.invalidate(userProfileProvider(userId));
      container.invalidate(hasUserProfileProvider(userId));
    }
  } catch (error) {
    logForceUpgradeError('invalidate error', error);
  }
  unawaited(
    NotificationService.instance.cancelAll().catchError(
      (Object error) => logForceUpgradeError('cancelAll error', error),
    ),
  );
}

void reportForceUpgradeToast(
  OverlayState? overlay,
  String message,
  KineticToastVariant variant,
) {
  if (overlay != null && overlay.mounted) {
    KineticToast.showOnOverlay(overlay, message, variant: variant);
  }
}

bool invokeForceUpgradeCallback(VoidCallback callback) {
  try {
    callback();
    return true;
  } catch (error) {
    logForceUpgradeError('onUpgraded error', error);
    return false;
  }
}

bool pushForceUpgradeAuthWrapper(
  NavigatorState navigator,
  ModalRoute<dynamic>? route,
) {
  final isCurrent = route?.isCurrent ?? false;
  if (!navigator.mounted || !isCurrent) {
    return false;
  }
  navigator.pushAndRemoveUntil(
    buildKineticAdaptiveRoute<void>(
      navigator.context,
      (_) => const AuthWrapper(),
    ),
    (_) => false,
  );
  return true;
}

String resolveForceUpgradeTitle(AppLanguage lang, bool isVi) {
  final translated = AppTranslations.get(
    'mandatory_password_upgrade_title',
    lang,
  ).trim();
  if (translated.isNotEmpty) {
    return translated;
  }
  return isVi ? 'Yêu cầu nâng cấp mật khẩu' : 'Mandatory password upgrade';
}

String forceUpgradeSessionExpiredText(bool isVi) => isVi
    ? 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.'
    : 'Your session has expired. Please sign in again.';

String forceUpgradeLogoutFailedText(bool isVi) => isVi
    ? 'Không thể đăng xuất lúc này. Vui lòng thử lại.'
    : 'Could not log out right now. Please try again.';

String forceUpgradePostSignOutFailedText(bool isVi) => isVi
    ? 'Đã cập nhật mật khẩu, nhưng không thể đăng xuất tự động. Vui lòng nhấn Đăng xuất.'
    : 'Password updated, but automatic sign-out failed. Please tap Log out.';

String forceUpgradeSuccessText(bool isVi) => isVi
    ? 'Đã nâng cấp mật khẩu thành công. Vui lòng đăng nhập bằng mật khẩu mới.'
    : 'Password upgraded successfully. Please log in with your new password.';

String forceUpgradeGenericErrorText(bool isVi) => isVi
    ? 'Không thể cập nhật mật khẩu. Vui lòng thử lại.'
    : 'Could not update password. Please try again.';
