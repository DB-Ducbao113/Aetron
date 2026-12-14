import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/material.dart';

final Animatable<double> _kWorkoutDeleteScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

Future<bool> showKineticDetailsDeleteDialog(
  BuildContext context, {
  required AppLanguage currentLang,
}) async {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  var confirmedByCallback = false;
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: AppTranslations.get('cancel', currentLang),
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (_, _, _) => KineticDetailsDeleteDialog(
      currentLang: currentLang,
      onConfirm: () => confirmedByCallback = true,
    ),
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(_kWorkoutDeleteScaleTween),
          child: child,
        ),
      );
    },
  );
  return result == true && confirmedByCallback;
}

class KineticDetailsDeleteDialog extends StatefulWidget {
  const KineticDetailsDeleteDialog({
    super.key,
    required this.currentLang,
    required this.onConfirm,
  });

  final AppLanguage currentLang;
  final VoidCallback onConfirm;

  @override
  State<KineticDetailsDeleteDialog> createState() =>
      _KineticDetailsDeleteDialogState();
}

class _KineticDetailsDeleteDialogState
    extends State<KineticDetailsDeleteDialog> {
  bool _resolved = false;

  void _resolve({required bool confirmed}) {
    if (_resolved || !mounted) {
      return;
    }
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (!navigator.mounted || (route?.isCurrent ?? false) != true) {
      return;
    }
    _resolved = true;
    if (confirmed) {
      widget.onConfirm();
    }
    if (navigator.canPop()) {
      navigator.pop(confirmed);
    }
  }

  Widget _buildActions({
    required bool stacked,
    required String cancelLabel,
    required String confirmLabel,
  }) {
    final cancelButton = KineticButton(
      label: cancelLabel,
      variant: KineticButtonVariant.secondary,
      height: KineticTokens.buttonHeight,
      preferNativeGlass: false,
      onPressed: () => _resolve(confirmed: false),
    );
    final confirmButton = KineticButton(
      label: confirmLabel,
      icon: BladeIcon.iconDataFor(BladeIconName.trash),
      variant: KineticButtonVariant.danger,
      height: KineticTokens.buttonHeight,
      preferNativeGlass: false,
      onPressed: () => _resolve(confirmed: true),
    );
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [confirmButton, const SizedBox(height: 10), cancelButton],
      );
    }
    return Row(
      children: [
        Expanded(child: cancelButton),
        const SizedBox(width: 10),
        Expanded(child: confirmButton),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final lang = widget.currentLang;
    final isVi = lang == AppLanguage.vi;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stacked = textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340;
    final title = AppTranslations.get('delete_workout', lang);
    final message = AppTranslations.get('confirm_delete_workout', lang);
    final cancelLabel = AppTranslations.get('cancel', lang);
    final confirmLabel = isVi ? 'Xóa' : 'Delete';

    return KineticGlassDialog(
      borderColor: resolveDestructiveDialogBorderColor(
        colors,
        highContrast: highContrast,
      ),
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Semantics(
        namesRoute: true,
        scopesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: ShapeDecoration(
                      color: KineticButtonStyleSpec.destructiveTintFill(colors),
                      shape: KineticTokens.squircleBorder(
                        KineticTokens.radiusMD,
                      ),
                    ),
                    child: Center(
                      child: BladeIcon(
                        BladeIconName.trash,
                        color: KineticButtonStyleSpec.destructiveInk(colors),
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.start,
                      style: KineticTypography.headlineSmall.copyWith(
                        color: colors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.25,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.start,
                style: KineticTypography.bodyMedium.copyWith(
                  color: colors.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              _buildActions(
                stacked: stacked,
                cancelLabel: cancelLabel,
                confirmLabel: confirmLabel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
