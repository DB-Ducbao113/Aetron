import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart'
    show BladeIcon, BladeIconName;
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_sf_symbol.dart';
import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Animatable<double> _confirmEnterScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutBack));

final Animatable<double> _confirmExitScaleTween = Tween<double>(
  begin: 0.95,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeInCubic));

enum AetronNoticeTone { info, success, error }

KineticToastVariant _mapNoticeTone(AetronNoticeTone tone) => switch (tone) {
  AetronNoticeTone.success => KineticToastVariant.success,
  AetronNoticeTone.error => KineticToastVariant.error,
  AetronNoticeTone.info => KineticToastVariant.info,
};

String _resolveBarrierDismissLabel(BuildContext context, bool isIOS) {
  if (isIOS) {
    final cupertinoLabel = Localizations.of<CupertinoLocalizations>(
      context,
      CupertinoLocalizations,
    )?.modalBarrierDismissLabel;
    if (cupertinoLabel != null) {
      return cupertinoLabel;
    }
  }
  return Localizations.of<MaterialLocalizations>(
        context,
        MaterialLocalizations,
      )?.modalBarrierDismissLabel ??
      'Dismiss';
}

Future<bool> showAetronConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  IconData? icon,
  bool destructive = false,
  bool highLegibility = false,
}) async {
  final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
  final isDark = context.kinetic.isDark;
  final rawIcon = icon ?? BladeIcon.iconDataFor(BladeIconName.info);
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  final barrierLabel =
      cancelLabel ?? _resolveBarrierDismissLabel(context, isIOS);
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: barrierLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.38 : 0.22),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240),
    pageBuilder: (dialogContext, _, _) => AetronConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      icon: rawIcon,
      destructive: destructive,
      highLegibility: highLegibility,
      onCancel: () {
        if (ModalRoute.of(dialogContext)?.isCurrent ?? false) {
          Navigator.of(dialogContext).pop(false);
        }
      },
      onConfirm: () {
        if (ModalRoute.of(dialogContext)?.isCurrent ?? false) {
          Navigator.of(dialogContext).pop(true);
        }
      },
    ),
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      final tween = animation.status == AnimationStatus.reverse
          ? _confirmExitScaleTween
          : _confirmEnterScaleTween;
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: animation.drive(tween), child: child),
      );
    },
  );
  return result ?? false;
}

void showAetronNotice(
  BuildContext context, {
  required String message,
  AetronNoticeTone tone = AetronNoticeTone.info,
}) {
  KineticToast.show(context, message, variant: _mapNoticeTone(tone));
}

class AetronConfirmDialog extends StatelessWidget {
  const AetronConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel,
    required this.icon,
    required this.destructive,
    this.highLegibility = false,
    required this.onCancel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String? cancelLabel;
  final IconData icon;
  final bool destructive;
  final bool highLegibility;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  String _resolveCancelLabel(BuildContext context) {
    if (cancelLabel != null) return cancelLabel!;
    final scope = context
        .findAncestorWidgetOfExactType<UncontrolledProviderScope>();
    if (scope != null) {
      return AppTranslations.get(
        'cancel',
        scope.container.read(appLanguageProvider),
      );
    }
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      final cupertinoCancel = Localizations.of<CupertinoLocalizations>(
        context,
        CupertinoLocalizations,
      )?.cancelButtonLabel;
      if (cupertinoCancel != null) {
        return cupertinoCancel;
      }
    }
    final isVi = Localizations.maybeLocaleOf(context)?.languageCode == 'vi';
    return AppTranslations.get(
      'cancel',
      isVi ? AppLanguage.vi : AppLanguage.en,
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final cancelButton = KineticButton(
      label: _resolveCancelLabel(context),
      variant: KineticButtonVariant.secondary,
      height: 48,
      onPressed: onCancel,
    );
    final confirmButton = KineticButton(
      label: confirmLabel,
      variant: destructive
          ? KineticButtonVariant.danger
          : KineticButtonVariant.primary,
      height: 48,
      onPressed: onConfirm,
    );
    if (MediaQuery.textScalerOf(context).scale(1.0) >= 1.35) {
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
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final accent = destructive
        ? KineticButtonStyleSpec.destructiveInk(colors)
        : colors.primary;
    final badgeFill = destructive
        ? KineticButtonStyleSpec.destructiveTintFill(colors)
        : colors.primary.withValues(alpha: 0.14);
    return KineticGlassDialog(
      borderColor: destructive
          ? resolveDestructiveDialogBorderColor(
              colors,
              highContrast: highContrast,
            )
          : null,
      padding: const EdgeInsets.all(20),
      highLegibility: highLegibility,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: ShapeDecoration(
                  color: badgeFill,
                  shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
                ),
                child: Center(
                  child: buildNativeMappedIcon(
                    isIOS: isIOS,
                    icon: icon,
                    size: 22,
                    color: accent,
                    strokeWidth: 1.8,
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
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.start,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          _buildActionButtons(context),
        ],
      ),
    );
  }
}

class AetronNotice extends StatelessWidget {
  const AetronNotice({super.key, required this.message, required this.tone});

  final String message;
  final AetronNoticeTone tone;

  @override
  Widget build(BuildContext context) =>
      KineticToastPill(message: message, variant: _mapNoticeTone(tone));
}
