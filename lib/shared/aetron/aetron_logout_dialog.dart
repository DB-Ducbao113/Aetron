import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AetronLogoutDialog extends ConsumerWidget {
  const AetronLogoutDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showKineticGlassSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => const AetronLogoutDialog(),
    );
  }

  void _popSafe(BuildContext context, bool value) {
    if (!context.mounted) {
      return;
    }
    final navigator = Navigator.maybeOf(context);
    if (navigator != null &&
        navigator.mounted &&
        (ModalRoute.of(context)?.isCurrent ?? false) &&
        navigator.canPop()) {
      navigator.pop(value);
    }
  }

  Widget _buildActions(BuildContext context, AppLanguage currentLang) {
    final width = MediaQuery.sizeOf(context).width;
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;
    final stackVertical = textScale >= 1.35 || width < 340.0;
    final cancelBtn = KineticButton(
      label: AppTranslations.get('cancel', currentLang),
      variant: KineticButtonVariant.secondary,
      height: 48,
      isFullWidth: true,
      onPressed: () => _popSafe(context, false),
    );
    final logoutBtn = KineticButton(
      label: AppTranslations.get('logout', currentLang),
      variant: KineticButtonVariant.danger,
      height: 48,
      isFullWidth: true,
      onPressed: () => _popSafe(context, true),
    );
    if (stackVertical) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [logoutBtn, const SizedBox(height: 10), cancelBtn],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelBtn),
        const SizedBox(width: 12),
        Expanded(child: logoutBtn),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.kinetic;
    final currentLang = ref.watch(appLanguageProvider);

    return KineticGlassBottomSheet(
      floating: true,
      showCloseButton: true,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 26),
      child: SingleChildScrollView(
        primary: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.dangerText.withValues(alpha: 0.14),
                border: Border.all(
                  color: colors.dangerText.withValues(alpha: 0.38),
                  width: 1.4,
                ),
              ),
              child: Center(
                child: BladeIcon(
                  BladeIconName.logout,
                  color: colors.dangerText,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                AppTranslations.get('logout_title', currentLang),
                style: KineticTypography.headlineSmall.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
                textAlign: TextAlign.start,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppTranslations.get('logout_sub', currentLang),
              style: KineticTypography.bodyMedium.copyWith(
                color: colors.textSecondary,
                height: 1.45,
              ),
              textAlign: TextAlign.start,
            ),
            const SizedBox(height: 26),
            _buildActions(context, currentLang),
          ],
        ),
      ),
    );
  }
}
