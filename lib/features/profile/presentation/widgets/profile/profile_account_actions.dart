import 'dart:async';
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/navigation/app_route_names.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/avatar_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/goal_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_setup_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/kinetic_avatar_source_sheet.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_confirm_dialog.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_route_helper.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/profile/profile_safe_user_helper.dart';
import 'package:fitness_exercise_application/features/settings/presentation/screens/settings_screen.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/account_delete_dialog.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void openProfileSettings(BuildContext context) {
  Navigator.of(
    context,
  ).push(buildProfilePageRoute<void>(context, (_) => const SettingsScreen()));
}

void openProfileBiometricsEditor(
  BuildContext context,
  WidgetRef ref, {
  required UserProfile? profile,
  required String? userId,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  Navigator.of(context)
      .push(
        buildProfilePageRoute<void>(
          context,
          (_) => profile != null
              ? ProfileSetupScreen(existingProfile: profile)
              : const ProfileSetupScreen(),
        ),
      )
      .then((_) {
        if (userId != null) {
          container.invalidate(userProfileProvider(userId));
        }
      });
}

void openProfileAvatarSourceSheet(BuildContext context, WidgetRef ref) {
  final currentLang = ref.read(appLanguageProvider);
  final profileAvatarUrl = ref
      .read(currentUserProfileProvider)
      .valueOrNull
      ?.avatarUrl;
  final avatarState = ref.read(avatarUploadProvider);
  final avatarUrl = avatarState.resolveAvatarUrl(profileAvatarUrl);
  final hasAvatar =
      avatarUrl != null && avatarUrl.isNotEmpty ||
      avatarState.localAvatarPathOverride != null;
  unawaited(
    showKineticGlassSheet<void>(
      context: context,
      builder: (_) => KineticAvatarSourceSheet(
        hasAvatar: hasAvatar,
        currentLang: currentLang,
      ),
    ),
  );
}

Future<void> confirmProfileDeleteAccount(
  BuildContext context,
  WidgetRef ref, {
  required AppLanguage lang,
}) async {
  final user = getSafeProfileUser();
  if (user == null) {
    return;
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final repo = ref.read(userProfileRepositoryProvider);
  final navigator = Navigator.of(context);
  void invalidateDeletedData() {
    container.invalidate(workoutListProvider);
    container.invalidate(userProfileProvider(user.id));
    container.invalidate(currentAvatarDisplayProvider);
    container.invalidate(userGoalProvider);
  }

  await runAccountDeleteFlow(
    context: context,
    language: lang,
    onDelete: () async {
      try {
        await repo.deleteAccount(user.id);
      } on AccountCleanupException {
        invalidateDeletedData();
        rethrow;
      }
      invalidateDeletedData();
    },
    onDeleted: () {
      if (navigator.mounted) {
        navigator.pushNamedAndRemoveUntil<void>(
          AppRouteNames.auth,
          (_) => false,
        );
      }
    },
  );
}

void _showSignOutError(NavigatorState rootNavigator, AppLanguage lang) {
  final toastContext =
      rootNavigator.overlay?.context ??
      (rootNavigator.mounted ? rootNavigator.context : null);
  if (toastContext == null || !toastContext.mounted) {
    return;
  }
  final message = lang == AppLanguage.vi
      ? 'Chưa thể đăng xuất. Vui lòng thử lại.'
      : 'Could not sign out. Please try again.';
  KineticToast.show(toastContext, message, variant: KineticToastVariant.error);
}

Future<void> confirmProfileLogout(
  BuildContext context,
  WidgetRef ref, {
  required AppLanguage lang,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final navigator = Navigator.of(context);
  final rootNavigator = Navigator.of(context, rootNavigator: true);
  final confirmed = await showProfileConfirmDialog(
    context: context,
    icon: BladeIconName.logout,
    title: AppTranslations.get('logout_title', lang),
    message: AppTranslations.get('logout_sub', lang),
    cancelLabel: AppTranslations.get('cancel', lang),
    confirmLabel: AppTranslations.get('logout', lang),
    isDestructive: true,
  );
  if (confirmed != true) {
    return;
  }
  try {
    await Supabase.instance.client.auth.signOut();
    container.invalidate(workoutListProvider);
    if (navigator.mounted) {
      navigator.pushNamedAndRemoveUntil<void>(AppRouteNames.auth, (_) => false);
    }
  } catch (error) {
    if (kDebugMode) {
      debugPrint('signOut failed: ${error.runtimeType}');
    }
    _showSignOutError(rootNavigator, lang);
  }
}
