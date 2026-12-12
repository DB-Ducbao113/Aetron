import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_cache_storage_stub.dart'
    if (dart.library.io) 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_cache_storage_io.dart'
    as cache_storage;
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_route_helper.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_button_style.dart'
    show KineticButtonStyleSpec;
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show Colors;
import 'package:flutter/widgets.dart';

final Animatable<double> _kSettingsConfirmScaleTween = Tween<double>(
  begin: 0.92,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

String? formatSettingsCacheBytes(int bytes) {
  if (bytes <= 0) {
    return null;
  }
  if (bytes < 512) {
    return '< 1 KB';
  }
  final kb = bytes / 1024.0;
  if (!kb.isFinite || kb <= 0.0) {
    return null;
  }
  final roundedKb = kb.round();
  if (roundedKb < 1024) {
    return '$roundedKb KB';
  }
  final mb = kb / 1024.0;
  if (!mb.isFinite) {
    return null;
  }
  final roundedMbTenths = (mb * 10.0).round();
  if (roundedMbTenths < 10240) {
    return '${mb.toStringAsFixed(1)} MB';
  }
  final gb = mb / 1024.0;
  if (!gb.isFinite) {
    return null;
  }
  return '${gb.toStringAsFixed(2)} GB';
}

Future<String?> estimateSettingsCacheSize() async {
  if (kIsWeb) {
    return null;
  }
  final total = await cache_storage.readSettingsTempCacheBytes();
  return formatSettingsCacheBytes(total);
}

Future<bool> purgeSettingsCache() async {
  PaintingBinding.instance.imageCache.clear();
  PaintingBinding.instance.imageCache.clearLiveImages();
  if (kIsWeb) {
    return true;
  }
  return cache_storage.clearSettingsTempCacheDir();
}

Widget _buildConfirmActions({
  required bool stacked,
  required bool isDestructive,
  required String cancelLabel,
  required String confirmLabel,
  required VoidCallback onCancel,
  required VoidCallback onConfirm,
}) {
  final cancelButton = KineticButton(
    label: cancelLabel,
    variant: KineticButtonVariant.secondary,
    height: KineticTokens.buttonHeight,
    onPressed: onCancel,
  );
  final confirmButton = KineticButton(
    label: confirmLabel,
    variant: isDestructive
        ? KineticButtonVariant.danger
        : KineticButtonVariant.primary,
    height: KineticTokens.buttonHeight,
    onPressed: onConfirm,
  );
  if (stacked) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [confirmButton, const SizedBox(height: 10.0), cancelButton],
    );
  }
  return Row(
    children: [
      Expanded(child: cancelButton),
      const SizedBox(width: 10.0),
      Expanded(child: confirmButton),
    ],
  );
}

Widget _buildConfirmContent({
  required BuildContext context,
  required BladeIconName icon,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  required bool isDestructive,
}) {
  final colors = context.kinetic;
  final highContrast =
      colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
  final accent = isDestructive
      ? KineticButtonStyleSpec.destructiveInk(colors)
      : colors.primary;
  final primaryFill = colors.primary.withValues(
    alpha: colors.isDark ? 0.18 : 0.12,
  );
  final badgeFill = isDestructive
      ? KineticButtonStyleSpec.destructiveTintFill(colors)
      : primaryFill;
  final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
  final textScale = rawScale.isFinite ? rawScale : 1.0;
  final stacked = textScale >= 1.35 || MediaQuery.sizeOf(context).width < 340.0;
  return KineticGlassDialog(
    borderColor: isDestructive
        ? resolveDestructiveDialogBorderColor(
            colors,
            highContrast: highContrast,
          )
        : null,
    padding: const EdgeInsets.fromLTRB(22.0, 22.0, 22.0, 20.0),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40.0,
                height: 40.0,
                decoration: ShapeDecoration(
                  color: badgeFill,
                  shape: KineticTokens.squircleBorder(KineticTokens.radiusMD),
                ),
                child: Center(
                  child: BladeIcon(icon, color: accent, size: 20.0),
                ),
              ),
              const SizedBox(width: 12.0),
              Expanded(
                child: Text(
                  title,
                  textAlign: TextAlign.start,
                  style: KineticTypography.headlineSmall.copyWith(
                    color: colors.textPrimary,
                    fontSize: 18.0,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12.0),
          Text(
            message,
            textAlign: TextAlign.start,
            style: KineticTypography.bodyMedium.copyWith(
              color: colors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22.0),
          _buildConfirmActions(
            stacked: stacked,
            isDestructive: isDestructive,
            cancelLabel: cancelLabel,
            confirmLabel: confirmLabel,
            onCancel: () => safePopSettingsRoute<bool>(context, false),
            onConfirm: () => safePopSettingsRoute<bool>(context, true),
          ),
        ],
      ),
    ),
  );
}

Future<bool?> showSettingsConfirmPrompt({
  required BuildContext context,
  required BladeIconName icon,
  required String title,
  required String message,
  required String cancelLabel,
  required String confirmLabel,
  bool isDestructive = true,
}) {
  final isDark = context.kinetic.isDark;
  final reduceMotion = NativeLiquidGlass.reduceMotionOf(context);
  return showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    barrierColor: Colors.black.withValues(alpha: isDark ? 0.44 : 0.24),
    transitionDuration: reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220),
    pageBuilder: (ctx, _, _) => _buildConfirmContent(
      context: ctx,
      icon: icon,
      title: title,
      message: message,
      cancelLabel: cancelLabel,
      confirmLabel: confirmLabel,
      isDestructive: isDestructive,
    ),
    transitionBuilder: (_, animation, _, child) {
      if (reduceMotion) {
        return child;
      }
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: animation.drive(_kSettingsConfirmScaleTween),
          child: child,
        ),
      );
    },
  );
}
