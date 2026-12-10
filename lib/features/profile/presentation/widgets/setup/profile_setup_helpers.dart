import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/auth/presentation/screens/auth_wrapper.dart';
import 'package:fitness_exercise_application/features/workout/presentation/providers/workout_providers.dart';
import 'package:fitness_exercise_application/shared/aetron/aetron_logout_dialog.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

User? readSafeSetupUser() {
  try {
    return Supabase.instance.client.auth.currentUser;
  } catch (_) {
    return null;
  }
}

String extractInitialDisplayName(User? user) {
  final metadata = user?.userMetadata;
  final raw =
      metadata?['display_name'] ?? metadata?['full_name'] ?? metadata?['name'];
  return raw is String ? raw.trim() : '';
}

String normalizeSetupGender(String? raw) {
  return raw?.toLowerCase() == 'female' ? 'female' : 'male';
}

void dismissSetupKeyboard() {
  FocusManager.instance.primaryFocus?.unfocus();
}

void showSetupOverlayToast(
  OverlayState? overlay,
  String message,
  KineticToastVariant variant,
) {
  if (overlay != null && overlay.mounted) {
    KineticToast.showOnOverlay(overlay, message, variant: variant);
  }
}

void trySafeMaybePop(BuildContext context) {
  final navigator = Navigator.maybeOf(context);
  final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
  if (navigator == null ||
      !navigator.mounted ||
      !isCurrent ||
      !navigator.canPop()) {
    return;
  }
  unawaited(navigator.maybePop());
}

bool isSetupHighContrast(BuildContext context, KineticColors colors) {
  return colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
}

bool shouldStackSetupActions(BuildContext context) {
  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
  return textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340;
}

double resolveSetupTextScale(BuildContext context, double baseFontSize) {
  if (!baseFontSize.isFinite || baseFontSize <= 0) {
    return 1.0;
  }
  final scaled = MediaQuery.textScalerOf(context).scale(baseFontSize);
  final ratio = scaled / baseFontSize;
  return ratio.isFinite ? ratio : 1.0;
}

Future<bool> confirmSetupLogout(BuildContext context) async {
  final navigator = Navigator.of(context);
  final route = ModalRoute.of(context);
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  final container = ProviderScope.containerOf(context, listen: false);
  final isVi = container.read(appLanguageProvider) == AppLanguage.vi;
  if (!(route?.isCurrent ?? false)) {
    return false;
  }
  try {
    final confirmed = await AetronLogoutDialog.show(context);
    if (confirmed != true) {
      return false;
    }
    await Supabase.instance.client.auth.signOut();
    container.invalidate(workoutListProvider);
    if (!navigator.mounted || !(route?.isCurrent ?? false)) {
      return false;
    }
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
  } catch (error) {
    if (kDebugMode) {
      debugPrint('[ProfileSetup] Logout failed: ${error.runtimeType}');
    }
    final message = isVi
        ? 'Chưa thể đăng xuất. Vui lòng thử lại.'
        : 'Could not sign out. Please try again.';
    showSetupOverlayToast(overlay, message, KineticToastVariant.error);
    return false;
  }
}
