import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

String resolveNotificationPermissionSubtitle({
  required bool loading,
  required bool granted,
  required AppLanguage lang,
}) {
  if (loading) {
    return AppTranslations.get('checking_access', lang);
  }
  final isVi = lang == AppLanguage.vi;
  if (granted) {
    return isVi
        ? 'Đã cho phép · Chạm để mở Cài đặt'
        : 'Allowed · Tap to open Settings';
  }
  return isVi
      ? 'Chưa cho phép · Bật trong Cài đặt'
      : 'Not allowed · Enable in Settings';
}

String resolveCameraPermissionSubtitle({
  required bool loading,
  required PermissionStatus status,
  required AppLanguage lang,
}) {
  if (loading) {
    return AppTranslations.get('checking_access', lang);
  }
  final isVi = lang == AppLanguage.vi;
  if (status.isGranted) {
    return AppTranslations.get('camera_ready', lang);
  }
  if (status.isRestricted || status.isPermanentlyDenied) {
    return isVi
        ? 'Quyền camera đang bị hạn chế trong Cài đặt'
        : 'Camera access is restricted in Settings';
  }
  if (status.isLimited) {
    return isVi
        ? 'Quyền camera giới hạn · Điều chỉnh trong Cài đặt'
        : 'Limited camera access · Manage in Settings';
  }
  return AppTranslations.get('camera_denied', lang);
}

String resolvePhotosPermissionSubtitle({
  required bool loading,
  required PermissionState status,
  required AppLanguage lang,
}) {
  if (loading) {
    return AppTranslations.get('checking_access', lang);
  }
  if (status == PermissionState.authorized) {
    return AppTranslations.get('photos_ready', lang);
  }
  if (status == PermissionState.limited) {
    return AppTranslations.get('photos_limited', lang);
  }
  return AppTranslations.get('photos_denied', lang);
}

String resolveLocationPermissionSubtitle({
  required bool loading,
  required PermissionStatus status,
  required AppLanguage lang,
}) {
  if (loading) {
    return AppTranslations.get('checking_access', lang);
  }
  final isVi = lang == AppLanguage.vi;
  if (status.isGranted) {
    return AppTranslations.get('location_ready', lang);
  }
  if (status.isRestricted || status.isPermanentlyDenied) {
    return AppTranslations.get('location_access_blocked', lang);
  }
  if (status.isLimited) {
    return isVi
        ? 'Quyền vị trí giới hạn · Điều chỉnh trong Cài đặt'
        : 'Limited location access · Manage in Settings';
  }
  return AppTranslations.get('location_denied', lang);
}

String permissionBadgeLabel({
  required bool isChecking,
  required bool isLimited,
  required bool isGranted,
  required bool isVi,
}) {
  if (isChecking) {
    return isVi ? 'Đang kiểm tra' : 'Checking';
  }
  if (isLimited) {
    return isVi ? 'Giới hạn' : 'Limited';
  }
  if (isGranted) {
    return isVi ? 'Đã cấp' : 'Allowed';
  }
  return isVi ? 'Chưa cấp' : 'Not allowed';
}

class SettingsPermissionStatusBadge extends StatelessWidget {
  const SettingsPermissionStatusBadge({
    super.key,
    required this.isGranted,
    required this.isLimited,
    required this.isChecking,
    required this.isVi,
  });

  final bool isGranted;
  final bool isLimited;
  final bool isChecking;
  final bool isVi;

  Color _resolveAccent(KineticColors colors) {
    if (isChecking) {
      return colors.textMuted;
    }
    if (isLimited) {
      return colors.tertiaryText;
    }
    return isGranted ? colors.successText : colors.textMuted;
  }

  Color _resolveBackground(KineticColors colors, Color accent) {
    if (isChecking || (!isGranted && !isLimited)) {
      return colors.surface2;
    }
    return accent.withValues(alpha: colors.isDark ? 0.20 : 0.14);
  }

  Widget _buildIndicator(Color accent) {
    if (isChecking) {
      return KineticLoadingIndicator(color: accent, width: 14.0, height: 5.0);
    }
    if (isLimited) {
      return BladeIcon(BladeIconName.info, size: 11.0, color: accent);
    }
    if (isGranted) {
      return BladeIcon(BladeIconName.check, size: 11.0, color: accent);
    }
    return Container(
      width: 7.0,
      height: 7.0,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final accent = _resolveAccent(colors);
    final label = permissionBadgeLabel(
      isChecking: isChecking,
      isLimited: isLimited,
      isGranted: isGranted,
      isVi: isVi,
    );

    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
        decoration: BoxDecoration(
          color: _resolveBackground(colors, accent),
          borderRadius: BorderRadius.circular(KineticTokens.radiusPill),
          border: highContrast
              ? Border.all(color: colors.borderControl, width: 1.2)
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildIndicator(accent),
            const SizedBox(width: 4.0),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KineticTypography.unitLabel.copyWith(
                  color: colors.textPrimary,
                  fontSize: 11.0,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
