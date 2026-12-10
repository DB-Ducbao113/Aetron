import 'dart:async';

import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_form_controller.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String profileSetupSuccessMessage({
  required bool isVi,
  required bool isEditing,
}) {
  if (isEditing) {
    return isVi ? 'Đã cập nhật hồ sơ' : 'Profile updated';
  }
  return isVi ? 'Đã tạo hồ sơ' : 'Profile created';
}

void reportProfileSetupFailure({
  required String tag,
  required Object error,
  required OverlayState? overlay,
  required String message,
}) {
  if (kDebugMode) {
    debugPrint('[ProfileSetupScreen] $tag: ${error.runtimeType}');
  }
  showSetupOverlayToast(overlay, message, KineticToastVariant.error);
}

Future<void> persistProfileSetup({
  required ProfileSetupFieldBundle fields,
  required UserProfile? existing,
  required bool useMetricUnits,
  required String gender,
  required ProviderContainer container,
}) async {
  final user = readSafeSetupUser();
  if (user == null) {
    throw StateError('No active user session');
  }
  if (existing != null && existing.userId != user.id) {
    throw StateError('Profile ownership mismatch');
  }
  final repository = container.read(userProfileRepositoryProvider);
  final profile = fields.buildUserProfile(
    user: user,
    existing: existing,
    useMetricUnits: useMetricUnits,
    gender: gender,
  );
  if (existing != null) {
    await repository.updateProfile(profile);
  } else {
    await repository.createProfile(profile);
  }
  if (readSafeSetupUser()?.id == user.id) {
    await syncSetupDisplayNameMetadata(fields.displayName.text);
  }
  container.invalidate(hasUserProfileProvider(user.id));
  container.invalidate(userProfileProvider(user.id));
}

Future<void> persistMetricUnitsChoice(
  ProviderContainer container,
  bool useMetricUnits,
) async {
  final prefs = await SharedPreferences.getInstance();
  final saved = await prefs.setBool(kMetricUnitsPrefKey, useMetricUnits);
  if (!saved) {
    throw StateError('Failed to persist metric units preference');
  }
  await container.refresh(metricUnitsPreferenceProvider.future);
}

bool completeProfileSetupNavigation(
  NavigatorState navigator,
  ModalRoute<dynamic>? route,
) {
  if (!navigator.mounted) {
    return false;
  }
  if ((route?.isCurrent ?? false) && navigator.canPop()) {
    navigator.pop();
    return true;
  }
  if (route == null || route.isCurrent) {
    unawaited(
      navigator.pushAndRemoveUntil(
        buildKineticAdaptiveRoute<void>(
          navigator.context,
          (_) => const AuthWrapper(),
        ),
        (_) => false,
      ),
    );
    return true;
  }
  return false;
}

Future<void> syncSetupDisplayNameMetadata(String rawName) async {
  final cleanDisplayName = rawName.trim();
  if (cleanDisplayName.isEmpty) {
    return;
  }
  try {
    await Supabase.instance.client.auth.updateUser(
      UserAttributes(data: {'display_name': cleanDisplayName}),
    );
  } catch (error) {
    if (kDebugMode) {
      debugPrint(
        '[ProfileSetupScreen] Metadata update failed: ${error.runtimeType}',
      );
    }
  }
}
