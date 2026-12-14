import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/kinetic_settings_section.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_coordinator.dart';
import 'package:fitness_exercise_application/features/settings/presentation/widgets/settings/settings_permission_status.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';

bool _statusOpensSystemSettings(bool granted, PermissionStatus status) =>
    granted || status.isPermanentlyDenied || status.isRestricted;

bool _photosOpensSystemSettings(bool granted, PermissionState status) =>
    granted ||
    status == PermissionState.denied ||
    status == PermissionState.restricted;

class SettingsPermissionsSection extends StatelessWidget {
  const SettingsPermissionsSection({
    super.key,
    required this.currentLang,
    required this.snapshot,
    required this.busy,
    required this.onNotificationTap,
    required this.onCameraTap,
    required this.onPhotosTap,
    required this.onLocationTap,
  });

  final AppLanguage currentLang;
  final SettingsPermissionSnapshot snapshot;
  final bool busy;
  final VoidCallback onNotificationTap;
  final VoidCallback onCameraTap;
  final VoidCallback onPhotosTap;
  final VoidCallback onLocationTap;

  VoidCallback? _guardTap(VoidCallback callback) => busy ? null : callback;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final isVi = currentLang == AppLanguage.vi;
    final rawScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackBadge = rawScale.isFinite && rawScale >= 1.6;
    final notifOpensOs = _statusOpensSystemSettings(
      snapshot.isNotificationGranted,
      snapshot.notificationStatus,
    );
    final cameraOpensOs = _statusOpensSystemSettings(
      snapshot.isCameraGranted,
      snapshot.cameraStatus,
    );
    final photosLimited = snapshot.photosStatus == PermissionState.limited;
    final photosOpensOs = _photosOpensSystemSettings(
      snapshot.isPhotosGranted,
      snapshot.photosStatus,
    );
    final locationOpensOs = _statusOpensSystemSettings(
      snapshot.isLocationGranted,
      snapshot.locationStatus,
    );

    return KineticSettingsSectionGroup(
      title: AppTranslations.get('privacy_access', currentLang),
      children: [
        _SettingsPermissionRow(
          key: const ValueKey('settings-permission-notifications'),
          icon: BladeIconName.bell,
          accentColor: colors.secondary,
          title: isVi ? 'Thông báo' : 'Notifications',
          subtitle: resolveNotificationPermissionSubtitle(
            loading: snapshot.loading,
            granted: snapshot.isNotificationGranted,
            lang: currentLang,
          ),
          isGranted: snapshot.isNotificationGranted,
          isLimited: snapshot.notificationStatus.isLimited,
          isChecking: snapshot.loading,
          opensSystemSettings: notifOpensOs,
          stackBadge: stackBadge,
          isVi: isVi,
          onTap: _guardTap(onNotificationTap),
        ),
        _SettingsPermissionRow(
          key: const ValueKey('settings-permission-camera'),
          icon: BladeIconName.cam,
          accentColor: colors.primary,
          title: AppTranslations.get('camera_access', currentLang),
          subtitle: resolveCameraPermissionSubtitle(
            loading: snapshot.loading,
            status: snapshot.cameraStatus,
            lang: currentLang,
          ),
          isGranted: snapshot.isCameraGranted,
          isLimited: snapshot.cameraStatus.isLimited,
          isChecking: snapshot.loading,
          opensSystemSettings: cameraOpensOs,
          stackBadge: stackBadge,
          isVi: isVi,
          onTap: _guardTap(onCameraTap),
        ),
        _SettingsPermissionRow(
          key: const ValueKey('settings-permission-photos'),
          icon: BladeIconName.layers,
          accentColor: colors.secondary,
          title: AppTranslations.get('photo_access', currentLang),
          subtitle: resolvePhotosPermissionSubtitle(
            loading: snapshot.loading,
            status: snapshot.photosStatus,
            lang: currentLang,
          ),
          isGranted: snapshot.isPhotosGranted,
          isLimited: photosLimited,
          isChecking: snapshot.loading,
          opensSystemSettings: photosOpensOs,
          stackBadge: stackBadge,
          isVi: isVi,
          onTap: _guardTap(onPhotosTap),
        ),
        _SettingsPermissionRow(
          key: const ValueKey('settings-permission-location'),
          icon: BladeIconName.gps,
          accentColor: colors.tertiary,
          title: AppTranslations.get('location_access', currentLang),
          subtitle: resolveLocationPermissionSubtitle(
            loading: snapshot.loading,
            status: snapshot.locationStatus,
            lang: currentLang,
          ),
          isGranted: snapshot.isLocationGranted,
          isLimited: snapshot.locationStatus.isLimited,
          isChecking: snapshot.loading,
          opensSystemSettings: locationOpensOs,
          stackBadge: stackBadge,
          isVi: isVi,
          onTap: _guardTap(onLocationTap),
        ),
      ],
    );
  }
}

class _SettingsPermissionRow extends StatelessWidget {
  const _SettingsPermissionRow({
    super.key,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.isGranted,
    required this.isLimited,
    required this.isChecking,
    required this.opensSystemSettings,
    required this.stackBadge,
    required this.isVi,
    required this.onTap,
  });

  final BladeIconName icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final bool isGranted;
  final bool isLimited;
  final bool isChecking;
  final bool opensSystemSettings;
  final bool stackBadge;
  final bool isVi;
  final VoidCallback? onTap;

  String _semanticHint() {
    if (opensSystemSettings) {
      return isVi ? 'mở Cài đặt' : 'open Settings';
    }
    return isVi ? 'yêu cầu quyền' : 'request permission';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final statusLabel = permissionBadgeLabel(
      isChecking: isChecking,
      isLimited: isLimited,
      isGranted: isGranted,
      isVi: isVi,
    );
    final trailingIcon = BladeIcon(
      opensSystemSettings ? BladeIconName.export : BladeIconName.chevR,
      size: 15.0,
      color: colors.textMuted,
    );
    final badge = SettingsPermissionStatusBadge(
      isGranted: isGranted,
      isLimited: isLimited,
      isChecking: isChecking,
      isVi: isVi,
    );
    final width = MediaQuery.sizeOf(context).width;
    final trailingMaxWidth = width < 360.0 ? 124.0 : 148.0;
    final iconBox = ExcludeSemantics(
      child: Container(
        width: 32.0,
        height: 32.0,
        decoration: ShapeDecoration(
          color: accentColor.withValues(alpha: colors.isDark ? 0.18 : 0.12),
          shape: KineticTokens.squircleBorder(KineticTokens.radiusSM),
        ),
        child: Center(
          child: BladeIcon(
            icon,
            size: 17.0,
            color: accentColor,
            strokeWidth: 1.7,
          ),
        ),
      ),
    );
    final copy = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.bodyLarge.copyWith(
            fontSize: 15.0,
            fontWeight: FontWeight.w500,
            color: colors.textPrimary,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          subtitle,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: KineticTypography.bodySmall.copyWith(
            color: colors.textSecondary,
            height: 1.35,
          ),
        ),
        if (stackBadge) ...[const SizedBox(height: 6.0), badge],
      ],
    );

    return Semantics(
      container: true,
      button: onTap != null,
      enabled: onTap != null,
      label: '$title, $statusLabel, ${_semanticHint()}',
      excludeSemantics: true,
      onTap: onTap,
      child: KineticPressable(
        onTap: onTap,
        haptic: onTap != null,
        pressedOpacity: 0.68,
        minHeight: 48.0,
        padding: const EdgeInsets.symmetric(
          horizontal: KineticTokens.spaceMD,
          vertical: 11.0,
        ),
        child: Row(
          children: [
            iconBox,
            const SizedBox(width: 12.0),
            Expanded(child: copy),
            const SizedBox(width: 8.0),
            if (stackBadge)
              trailingIcon
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: trailingMaxWidth),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: badge),
                    const SizedBox(width: 6.0),
                    trailingIcon,
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
