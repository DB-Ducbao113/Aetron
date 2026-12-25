import 'package:fitness_exercise_application/core/services/notification_service.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

String _bannerTitle(bool isDenied, bool isVi) {
  if (isDenied) {
    return isVi
        ? 'Thông báo bị tắt trong hệ thống'
        : 'Notifications are off in Settings';
  }
  return isVi
      ? 'Chưa cấp quyền thông báo trên thiết bị'
      : 'System notification permission required';
}

String _bannerActionLabel(bool isDenied, bool isVi) {
  if (isDenied) {
    return isVi ? 'Mở' : 'Open';
  }
  return isVi ? 'Bật' : 'Enable';
}

BorderSide _resolveBannerBorder({
  required KineticColors colors,
  required Color accent,
  required bool highContrast,
}) {
  if (highContrast) {
    return BorderSide(color: colors.borderControl, width: 1.5);
  }
  return BorderSide(color: accent.withValues(alpha: 0.36), width: 0.5);
}

Widget _buildBannerLayout({
  required bool stacked,
  required Widget iconBox,
  required Widget copy,
  required Widget actionButton,
}) {
  final headerRow = Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      iconBox,
      const SizedBox(width: 12.0),
      Expanded(child: copy),
      if (!stacked) ...[const SizedBox(width: 8.0), actionButton],
    ],
  );
  if (!stacked) {
    return headerRow;
  }
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [headerRow, const SizedBox(height: 8.0), actionButton],
  );
}

class NotificationOsPermissionBanner extends StatelessWidget {
  const NotificationOsPermissionBanner({
    super.key,
    required this.osPermissionState,
    required this.isVi,
    required this.onOpenSettings,
    required this.onRequestEnable,
  });

  final NotificationOsPermissionState osPermissionState;
  final bool isVi;
  final VoidCallback onOpenSettings;
  final VoidCallback onRequestEnable;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final isDenied = osPermissionState == NotificationOsPermissionState.denied;
    final accent = isDenied ? colors.dangerText : colors.primary;
    final iconAlpha = colors.isDark ? 0.20 : 0.14;
    final fillAlpha = colors.isDark ? 0.14 : 0.10;
    final subtitle = isVi
        ? 'Bật quyền để nhận nhắc nhở đúng giờ.'
        : 'Allow notifications in Settings to receive timely alerts.';
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final textScale = rawScale.isFinite ? rawScale : 1.0;
    final iconBox = ExcludeSemantics(
      child: Container(
        width: 32.0,
        height: 32.0,
        decoration: ShapeDecoration(
          color: accent.withValues(alpha: iconAlpha),
          shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
        ),
        child: Center(
          child: BladeIcon(BladeIconName.bell, color: accent, size: 17.0),
        ),
      ),
    );
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _bannerTitle(isDenied, isVi),
          style: KineticTypography.bodyMedium.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          subtitle,
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.35,
          ),
        ),
      ],
    );
    final actionButton = KineticTextAction(
      label: _bannerActionLabel(isDenied, isVi),
      color: colors.textPrimary,
      style: KineticTextActionStyle.tinted,
      fontSize: 13.0,
      fontWeight: FontWeight.w700,
      onPressed: isDenied ? onOpenSettings : onRequestEnable,
    );

    return Container(
      padding: const EdgeInsets.all(KineticTokens.spaceMD),
      decoration: ShapeDecoration(
        color: accent.withValues(alpha: fillAlpha),
        shape: KineticTokens.squircleBorder(
          KineticTokens.radiusInsetGrouped,
          side: _resolveBannerBorder(
            colors: colors,
            accent: accent,
            highContrast: highContrast,
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (_, constraints) => _buildBannerLayout(
          stacked: textScale >= 1.35 || constraints.maxWidth < 290.0,
          iconBox: iconBox,
          copy: copy,
          actionButton: actionButton,
        ),
      ),
    );
  }
}
