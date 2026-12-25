import 'dart:async' show unawaited;

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/notification_scheduler.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/home/presentation/providers/streak_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/edit_display_name_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_security_sheet.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/notification_settings_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_cache_action.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/account_delete_dialog.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void _logSettingsSchedulerError(Object error) {
  if (kDebugMode) {
    debugPrint('Notification scheduler error: ${error.runtimeType}');
  }
}

void _invalidateUserProviders(ProviderContainer container, String? userId) {
  container.invalidate(workoutListProvider);
  container.invalidate(userGoalProvider);
  container.invalidate(currentAvatarDisplayProvider);
  if (userId != null) {
    container.invalidate(userProfileProvider(userId));
  }
}

Future<void> persistSettingsNotificationsEnabled({
  required ProviderContainer container,
  required bool value,
  required bool useMetricUnits,
}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(kNotificationsPrefKey, value);
  try {
    container.invalidate(notificationsPreferenceProvider);
    container.invalidate(notificationSettingsProvider);
    final lang = container.read(appLanguageProvider);
    final workoutState = container.read(workoutListProvider);
    final workouts = workoutState.valueOrNull ?? const [];
    final activeGoal = container.read(userGoalProvider).valueOrNull;
    final streak = container.read(streakProvider).currentStreak;
    String? userId;
    var isAuthenticated = false;
    try {
      userId = container.read(currentUserIdProvider);
      isAuthenticated = userId != null && userId.isNotEmpty;
    } catch (_) {
      userId = null;
    }
    unawaited(
      NotificationScheduler.refreshSchedules(
        userId: userId,
        isAuthenticated: isAuthenticated,
        notificationsEnabled: value,
        workoutRemindersEnabled:
            prefs.getBool(kWorkoutRemindersPrefKey) ?? true,
        morningReminderTime: prefs.getString(kMorningTimePrefKey) ?? '08:00',
        goalProgressEnabled: prefs.getBool(kGoalProgressPrefKey) ?? true,
        eveningCheckInEnabled: prefs.getBool(kEveningCheckInPrefKey) ?? true,
        eveningCheckInTime: prefs.getString(kEveningTimePrefKey) ?? '20:00',
        achievementEnabled: prefs.getBool(kAchievementPrefKey) ?? true,
        streakRemindersEnabled: prefs.getBool(kStreakRemindersPrefKey) ?? true,
        inactivityRemindersEnabled:
            prefs.getBool(kInactivityRemindersPrefKey) ?? true,
        quietHoursEnabled: prefs.getBool(kQuietHoursPrefKey) ?? true,
        quietHoursStart: prefs.getString(kQuietHoursStartPrefKey) ?? '22:00',
        quietHoursEnd: prefs.getString(kQuietHoursEndPrefKey) ?? '07:00',
        lang: lang,
        workouts: workouts,
        hasLoadedWorkouts:
            !workoutState.isLoading &&
            !workoutState.hasError &&
            workoutState.hasValue,
        activeGoal: activeGoal,
        currentStreak: streak,
        useMetricUnits: useMetricUnits,
      ).catchError(_logSettingsSchedulerError),
    );
  } catch (error) {
    _logSettingsSchedulerError(error);
  }
}

Future<void> runSettingsSignOut({
  required BuildContext context,
  required AppLanguage lang,
}) async {
  final isVi = lang == AppLanguage.vi;
  final signedOutUserId = getSafeSettingsUser()?.id;
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final message = isVi
      ? 'Bạn có chắc chắn muốn đăng xuất? Các buổi tập chưa đồng bộ vẫn được lưu trên thiết bị này cho đến khi bạn đăng nhập lại.'
      : 'Are you sure you want to log out? Unsynced workouts remain stored on this device until you sign back in.';
  final confirmed = await showSettingsConfirmPrompt(
    context: context,
    icon: BladeIconName.logout,
    title: AppTranslations.get('logout_title', lang),
    message: message,
    cancelLabel: AppTranslations.get('cancel', lang),
    confirmLabel: AppTranslations.get('logout', lang),
    isDestructive: true,
  );
  if (confirmed != true) {
    return;
  }
  try {
    await Supabase.instance.client.auth.signOut();
    _invalidateUserProviders(container, signedOutUserId);
    if (navigator.mounted) {
      await navigator.pushNamedAndRemoveUntil<void>(
        AppRouteNames.auth,
        (_) => false,
      );
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Settings signOut failed: ${error.runtimeType}');
    }
    if (overlay != null && overlay.mounted) {
      final errorText = isVi
          ? 'Chưa thể đăng xuất. Vui lòng thử lại.'
          : 'Could not sign out. Please try again.';
      KineticToast.showOnOverlay(
        overlay,
        errorText,
        variant: KineticToastVariant.error,
      );
    }
  }
}

Future<void> runSettingsDeleteAccount({
  required BuildContext context,
  required WidgetRef ref,
  required AppLanguage lang,
}) async {
  final user = getSafeSettingsUser();
  if (user == null) {
    return;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = ref.read(userProfileRepositoryProvider);
  final navigator = Navigator.of(context);
  await runAccountDeleteFlow(
    context: context,
    language: lang,
    onDelete: () async {
      await repo.deleteAccount(user.id);
      _invalidateUserProviders(container, user.id);
    },
    onDeleted: () {
      if (navigator.mounted) {
        unawaited(
          navigator.pushNamedAndRemoveUntil<void>(
            AppRouteNames.auth,
            (_) => false,
          ),
        );
      }
    },
  );
}

void _showCacheClearToast(
  OverlayState? overlay, {
  required bool cleared,
  required bool isVi,
}) {
  if (overlay == null || !overlay.mounted) {
    return;
  }
  final successMsg = isVi ? 'Đã xóa bộ nhớ đệm' : 'Cache cleared';
  final errorMsg = isVi ? 'Không thể xóa bộ nhớ đệm' : 'Could not clear cache';
  KineticToast.showOnOverlay(
    overlay,
    cleared ? successMsg : errorMsg,
    variant: cleared ? KineticToastVariant.success : KineticToastVariant.error,
  );
}

Future<bool> confirmAndClearSettingsCache({
  required BuildContext context,
  required AppLanguage lang,
  required VoidCallback onStart,
  required ValueChanged<String?> onFinish,
}) async {
  final isVi = lang == AppLanguage.vi;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final confirmed = await showSettingsConfirmPrompt(
    context: context,
    icon: BladeIconName.trash,
    title: AppTranslations.get('clear_cache', lang),
    message: AppTranslations.get('clear_cache_confirm', lang),
    cancelLabel: AppTranslations.get('cancel', lang),
    confirmLabel: AppTranslations.get('clear', lang),
    isDestructive: true,
  );
  if (confirmed != true) {
    return false;
  }
  onStart();
  var cleared = false;
  String? remainingSize;
  try {
    cleared = await purgeSettingsCache();
    remainingSize = await estimateSettingsCacheSize();
  } catch (error) {
    if (kDebugMode) {
      debugPrint('Clear cache failed: ${error.runtimeType}');
    }
    remainingSize = await estimateSettingsCacheSize();
  } finally {
    onFinish(remainingSize);
  }
  _showCacheClearToast(overlay, cleared: cleared, isVi: isVi);
  return cleared;
}

Future<bool> editSettingsDisplayName({
  required BuildContext context,
  required User? user,
  required AppLanguage lang,
}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final updated = await showEditDisplayNameSheet(
    context,
    currentName: resolveSettingsDisplayName(user),
  );
  if (updated != true) {
    return false;
  }
  if (overlay != null && overlay.mounted) {
    final msg = lang == AppLanguage.vi
        ? 'Đã cập nhật tên hiển thị'
        : 'Display name updated';
    KineticToast.showOnOverlay(
      overlay,
      msg,
      variant: KineticToastVariant.success,
    );
  }
  return true;
}

Future<void> openSettingsSecuritySheet({
  required BuildContext context,
  required User? user,
  required AppLanguage lang,
  required Future<void> Function() onDeleteAccount,
}) => showProfileSecuritySheet(
  context,
  accountUsername: resolveSettingsAccountUsername(user),
  currentLang: lang,
  onDeleteAccount: onDeleteAccount,
);
