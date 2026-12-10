import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_start_error_spec.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_startup_preflight.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Animatable<double> _kStartErrorDialogOpacity = CurveTween(
  curve: Curves.easeOutCubic,
);
final Animatable<double> _kStartErrorDialogScale = Tween<double>(
  begin: 1.08,
  end: 1.0,
).chain(_kStartErrorDialogOpacity);

void _noopExit() {}

Future<void> presentRecordStartErrorForScreen({
  required BuildContext context,
  required WidgetRef ref,
  required RecordStartupPreflight preflight,
  required String code,
  required VoidCallback onExitScreen,
}) {
  final status = ref.read(workoutSessionProvider).status;
  final isLive =
      status == RecordingState.active || status == RecordingState.paused;
  return showRecordStartErrorDialog(
    context,
    code: code,
    isVi: ref.read(appLanguageProvider) == AppLanguage.vi,
    onRetry: preflight.begin,
    onOpenSettings: (openSettings) async {
      if (!isLive) {
        onExitScreen();
      }
      await openRecordSettingsSafely(openSettings);
    },
    onStartWithSteps: preflight.startWithStepsAfterGpsFailure,
    onExitScreen: isLive ? _noopExit : onExitScreen,
  );
}

Future<void> showRecordStartErrorDialog(
  BuildContext context, {
  required String code,
  required bool isVi,
  required Future<void> Function() onRetry,
  required Future<void> Function(Future<bool> Function()) onOpenSettings,
  required VoidCallback onStartWithSteps,
  required VoidCallback onExitScreen,
}) {
  final isIOS = !kIsWeb && Theme.of(context).platform == TargetPlatform.iOS;
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final spec = resolveRecordStartErrorSpec(
    code: code,
    isVi: isVi,
    isIOS: isIOS,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    onStartWithSteps: onStartWithSteps,
    onExitScreen: onExitScreen,
  );

  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.48 : 0.28),
    transitionDuration: reduceMotion ? Duration.zero : KineticTokens.animFast,
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation.drive(_kStartErrorDialogOpacity),
        child: ScaleTransition(
          scale: animation.drive(_kStartErrorDialogScale),
          child: child,
        ),
      );
    },
    pageBuilder: (ctx, _, _) {
      final colors = ctx.kinetic;
      final secondary = spec.onSecondary;
      final secondaryLabel = spec.secondaryLabel;
      final fullWidth = shouldStackRecordActions(ctx);
      return PopScope(
        canPop: false,
        child: alignToRightPaneIfSplit(
          ctx,
          KineticGlassDialog(
            highLegibility: true,
            title: Semantics(
              header: true,
              child: Text(
                spec.title,
                style: KineticTypography.headlineSmall.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            content: Text(
              spec.message,
              style: KineticTypography.bodyMedium.copyWith(
                color: colors.textSecondary,
              ),
            ),
            actions: [
              KineticButton(
                label: isVi ? 'Hủy bỏ' : 'Cancel',
                variant: KineticButtonVariant.ghost,
                isFullWidth: fullWidth,
                preferNativeGlass: false,
                onPressed: () {
                  if (popRecordRouteIfCurrent(ctx)) {
                    onExitScreen();
                  }
                },
              ),
              if (secondary != null && secondaryLabel != null)
                KineticButton(
                  label: secondaryLabel,
                  variant: KineticButtonVariant.secondary,
                  isFullWidth: fullWidth,
                  preferNativeGlass: false,
                  onPressed: () {
                    if (popRecordRouteIfCurrent(ctx)) {
                      secondary();
                    }
                  },
                ),
              KineticButton(
                label: spec.actionLabel,
                variant: KineticButtonVariant.primary,
                isFullWidth: fullWidth,
                preferNativeGlass: false,
                onPressed: () {
                  if (popRecordRouteIfCurrent(ctx)) {
                    guardRecordAsync(spec.onAction(), 'RecordStartErrorAction');
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
