import 'dart:async';

import 'package:fitness_exercise_application/app/bootstrap.dart';
import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/login_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Set<String> _oauthProviders = <String>{
  'google',
  'facebook',
  'apple',
  'oauth',
};

void logAuthWrapperError(String label, Object error) {
  if (kDebugMode) {
    debugPrint('[AuthWrapper] $label: ${error.runtimeType}');
  }
}

Future<SharedPreferences?> loadAuthWelcomePreferences(
  ValueChanged<bool> onFailedChanged,
) {
  return SharedPreferences.getInstance()
      .then<SharedPreferences?>((prefs) {
        onFailedChanged(false);
        return prefs;
      })
      .catchError((Object error) {
        onFailedChanged(true);
        logAuthWrapperError('prefs init error', error);
        return null;
      });
}

Future<void> saveAuthWelcomeSeen(
  Future<SharedPreferences?> prefsFuture,
  String key,
) async {
  try {
    final prefs = await prefsFuture;
    if (prefs != null) {
      await prefs.setBool(key, true);
    }
  } catch (error) {
    logAuthWrapperError('welcome pref error', error);
  }
}

void invalidateAuthAccountProviders(WidgetRef ref, {String? previousUserId}) {
  ref.invalidate(workoutListProvider);
  ref.invalidate(userGoalProvider);
  ref.invalidate(avatarUploadProvider);
  if (previousUserId != null) {
    ref.invalidate(userProfileProvider(previousUserId));
    ref.invalidate(hasUserProfileProvider(previousUserId));
  }
  unawaited(
    NotificationService.instance.cancelAll().catchError(
      (Object error) => logAuthWrapperError('cancelAll error', error),
    ),
  );
}

void showAuthSignOutErrorToast(OverlayState? overlay, bool isVi) {
  if (overlay == null || !overlay.mounted) {
    return;
  }
  final message = isVi
      ? 'Không thể đăng xuất lúc này. Vui lòng thử lại.'
      : 'Unable to sign out right now. Please try again.';
  KineticToast.showOnOverlay(
    overlay,
    message,
    variant: KineticToastVariant.error,
  );
}

void navigateToAuthLogin(NavigatorState navigator, ModalRoute<dynamic>? route) {
  if (!navigator.mounted || !(route?.isCurrent ?? false)) {
    return;
  }
  navigator.pushAndRemoveUntil(
    buildKineticAdaptiveRoute<void>(
      navigator.context,
      (_) => const LoginScreen(),
    ),
    (r) => false,
  );
}

String? resolveAuthLoginError(Object? error, bool isVi) {
  if (error == null) {
    return null;
  }
  final errStr = error.toString().toLowerCase();
  final isResetError =
      errStr.contains('expired') ||
      errStr.contains('invalid token') ||
      errStr.contains('otp');
  if (!isResetError) {
    return null;
  }
  return isVi
      ? 'Đường dẫn khôi phục mật khẩu đã hết hạn hoặc không hợp lệ. Vui lòng yêu cầu lại.'
      : 'Password reset link has expired or is invalid. Please request a new one.';
}

Future<void> hydrateAuthUser(WidgetRef ref, String userId) async {
  try {
    await ref.read(appBootstrapServiceProvider).hydrateUser(userId);
  } catch (error) {
    logAuthWrapperError('hydrateUser error', error);
  }
}

Future<void> refreshAuthProfileWithTimeout(WidgetRef ref, String userId) async {
  ref.invalidate(hasUserProfileProvider(userId));
  final refreshFuture = ref.read(hasUserProfileProvider(userId).future)
    ..ignore();
  await Future.any<Object?>([
    refreshFuture,
    Future<void>.delayed(const Duration(seconds: 5)),
  ]);
}

bool isAuthPasswordUpgraded(Session session) {
  final metadata = session.user.userMetadata ?? const <String, dynamic>{};
  return isAuthOAuthUser(session) || (metadata['password_upgraded_v1'] == true);
}

bool isAuthOAuthUser(Session session) {
  final appMetadata = session.user.appMetadata;
  final provider = (appMetadata['provider'] ?? '').toString().toLowerCase();
  final rawProviders = appMetadata['providers'];
  final providers = rawProviders is List
      ? rawProviders.map((item) => item.toString().toLowerCase()).toList()
      : const <String>[];
  final identities = session.user.identities ?? const <UserIdentity>[];
  return _oauthProviders.contains(provider) ||
      providers.any(_oauthProviders.contains) ||
      identities.any((item) => item.provider.toLowerCase() != 'email');
}
