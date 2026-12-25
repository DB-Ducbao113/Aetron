import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_surface_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

class RecordSaveFailedOverlay extends StatelessWidget {
  const RecordSaveFailedOverlay({
    super.key,
    required this.currentLang,
    required this.isRetrying,
    required this.onRetry,
    this.onClose,
  });

  final AppLanguage currentLang;
  final bool isRetrying;
  final VoidCallback onRetry;
  final VoidCallback? onClose;

  void _handleClose(BuildContext context) {
    final callback = onClose;
    if (callback != null) {
      callback();
      return;
    }
    guardRecordAsync(Navigator.of(context).maybePop(), 'RecordSaveFailedClose');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final dangerInk = resolveRecordDangerInk(
      colors,
      highContrast: highContrast,
    );
    final title = AppTranslations.get('recording_save_failed', currentLang);
    final message = AppTranslations.get(
      'recording_save_retry_message',
      currentLang,
    );
    final retryLabel = AppTranslations.get('recording_retry_save', currentLang);
    final closeLabel = currentLang == AppLanguage.vi ? 'Đóng' : 'Close';

    final content = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.destructiveFill.withValues(
                        alpha: colors.isDark ? 0.22 : 0.12,
                      ),
                      border: Border.all(
                        color: highContrast
                            ? colors.borderControl
                            : dangerInk.withValues(alpha: 0.45),
                        width: highContrast ? 1.5 : 0.5,
                      ),
                    ),
                    child: SizedBox.square(
                      dimension: 52,
                      child: Center(
                        child: BladeIcon(
                          BladeIconName.shield,
                          size: 24,
                          color: dangerInk,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          textAlign: TextAlign.start,
                          style: KineticTypography.headlineSmall.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.start,
                        style: KineticTypography.bodyMedium.copyWith(
                          color: colors.textSecondary,
                          height: 1.42,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                KineticButton(
                  label: retryLabel,
                  icon: BladeIcon.iconDataFor(BladeIconName.refresh),
                  isLoading: isRetrying,
                  preferNativeGlass: false,
                  onPressed: isRetrying ? null : onRetry,
                ),
                const SizedBox(height: 10),
                KineticButton(
                  label: closeLabel,
                  icon: BladeIcon.iconDataFor(BladeIconName.x),
                  variant: KineticButtonVariant.secondary,
                  preferNativeGlass: false,
                  onPressed: isRetrying ? null : () => _handleClose(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return BlockSemantics(
      blocking: true,
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(
              child: ModalBarrier(
                dismissible: false,
                color: Colors.transparent,
              ),
            ),
            alignToRightPaneIfSplit(
              context,
              SizedBox.expand(
                child: ColoredBox(color: colors.background, child: content),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
