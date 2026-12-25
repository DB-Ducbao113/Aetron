import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

class RecordStartErrorSpec {
  const RecordStartErrorSpec({
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String message;
  final String actionLabel;
  final Future<void> Function() onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
}

String _locationDisabledMessage({required bool isVi, required bool isIOS}) {
  if (kIsWeb) {
    return isVi
        ? 'Hãy cho phép trang web truy cập vị trí rồi thử lại.'
        : 'Allow location access for this website, then try again.';
  }
  if (isIOS) {
    return isVi
        ? 'Bật Dịch vụ định vị trong Cài đặt > Quyền riêng tư & Bảo mật, sau đó quay lại và nhấn Bắt đầu.'
        : 'In Settings, open Privacy & Security and turn on Location Services. Return and tap Start.';
  }
  return isVi
      ? 'Bật Vị trí trong Cài đặt, sau đó quay lại và nhấn Bắt đầu.'
      : 'Turn on Location in Settings. Return and tap Start.';
}

String _locationPermissionMessage({required bool isVi, required bool isIOS}) {
  if (kIsWeb) {
    return isVi
        ? 'Hãy cho phép trang web truy cập vị trí rồi thử lại.'
        : 'Allow location access for this website, then try again.';
  }
  if (isIOS) {
    return isVi
        ? 'Trong Cài đặt > Quyền riêng tư & Bảo mật > Dịch vụ định vị, chọn Aetron rồi chọn Khi dùng ứng dụng. Quay lại và nhấn Bắt đầu.'
        : 'Go to Settings > Privacy & Security > Location Services > Aetron. Choose While Using the App, then return and tap Start.';
  }
  return isVi
      ? 'Trong Cài đặt của Aetron, chọn Quyền rồi cho phép truy cập Vị trí khi dùng ứng dụng. Quay lại và nhấn Bắt đầu.'
      : 'In Aetron Settings, open Permissions and allow Location while using the app. Return and tap Start.';
}

String _motionForeverMessage({required bool isVi, required bool isIOS}) {
  if (kIsWeb) {
    return isVi
        ? 'Hãy cho phép trang web truy cập cảm biến chuyển động rồi thử lại.'
        : 'Allow motion sensor access for this website, then try again.';
  }
  if (isIOS) {
    return isVi
        ? 'Bật Chuyển động & Thể chất trong Cài đặt của Aetron. Quay lại và nhấn Bắt đầu.'
        : 'Turn on Motion & Fitness in Aetron Settings. Return and tap Start.';
  }
  return isVi
      ? 'Cho phép Hoạt động thể chất trong mục Quyền của Aetron. Quay lại và nhấn Bắt đầu.'
      : 'Allow Physical activity under Aetron Permissions. Return and tap Start.';
}

Future<void> _safeOpenSettings(
  Future<void> Function(Future<bool> Function()) onOpenSettings,
  Future<bool> Function() launcher,
) async {
  try {
    await onOpenSettings(launcher);
  } catch (error) {
    if (kDebugMode) {
      debugPrint('[RecordOpenSettings] ${error.runtimeType}');
    }
  }
}

RecordStartErrorSpec _settingsOrRetrySpec({
  required String title,
  required String message,
  required bool isVi,
  required Future<void> Function() onRetry,
  required Future<void> Function(Future<bool> Function()) onOpenSettings,
  required Future<bool> Function() launcher,
  VoidCallback? onStartWithSteps,
}) {
  final openLabel = isVi ? 'Mở cài đặt' : 'Open Settings';
  final retryLabel = isVi ? 'Thử lại' : 'Try Again';
  return RecordStartErrorSpec(
    title: title,
    message: message,
    actionLabel: kIsWeb ? retryLabel : openLabel,
    onAction: kIsWeb
        ? onRetry
        : () => _safeOpenSettings(onOpenSettings, launcher),
    secondaryLabel: onStartWithSteps == null
        ? null
        : (isVi ? 'Tập bằng bước chân' : 'Start with Steps'),
    onSecondary: onStartWithSteps,
  );
}

RecordStartErrorSpec _locationPermissionSpec({
  required bool blocked,
  required bool isVi,
  required bool isIOS,
  required Future<void> Function() onRetry,
  required Future<void> Function(Future<bool> Function()) onOpenSettings,
  VoidCallback? onStartWithSteps,
}) {
  final blockedTitle = isVi ? 'Quyền Vị Trí Bị Chặn' : 'Permission Blocked';
  final neededTitle = isVi ? 'Cần Quyền Vị Trí' : 'Location Permission Needed';
  return _settingsOrRetrySpec(
    title: blocked ? blockedTitle : neededTitle,
    message: _locationPermissionMessage(isVi: isVi, isIOS: isIOS),
    isVi: isVi,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    launcher: Geolocator.openAppSettings,
    onStartWithSteps: onStartWithSteps,
  );
}

RecordStartErrorSpec _motionDeniedSpec({
  required bool isVi,
  required Future<void> Function() onRetry,
}) => RecordStartErrorSpec(
  title: isVi ? 'Cần Quyền Cảm Biến Bước' : 'Motion Permission Needed',
  message: isVi
      ? 'Cho phép truy cập dữ liệu chuyển động khi được hỏi để đếm bước khi GPS yếu.'
      : 'When asked, allow motion access so Aetron can count steps when GPS is weak.',
  actionLabel: isVi ? 'Thử lại' : 'Try Again',
  onAction: onRetry,
);

RecordStartErrorSpec _gpsLockFailedSpec({
  required bool isVi,
  required Future<void> Function() onRetry,
  required VoidCallback onStartWithSteps,
}) => RecordStartErrorSpec(
  title: isVi ? 'Chưa Bắt Được Tín Hiệu GPS' : 'GPS Signal Needed',
  message: isVi
      ? 'Không thể kết nối vệ tinh GPS lúc này. Bạn có thể di chuyển ra nơi thoáng hơn để thử lại, hoặc bắt đầu tập ngay bằng cảm biến bước chân.'
      : 'Could not connect to GPS satellites. Move to an open area to try again, or start tracking now using step sensors.',
  actionLabel: isVi ? 'Thử lại' : 'Try Again',
  onAction: onRetry,
  secondaryLabel: isVi ? 'Tập bằng bước chân' : 'Start with Steps',
  onSecondary: onStartWithSteps,
);

RecordStartErrorSpec resolveRecordStartErrorSpec({
  required String code,
  required bool isVi,
  required bool isIOS,
  required Future<void> Function() onRetry,
  required Future<void> Function(Future<bool> Function()) onOpenSettings,
  required VoidCallback onStartWithSteps,
  required VoidCallback onExitScreen,
}) => switch (code) {
  'location_disabled' => _settingsOrRetrySpec(
    title: isVi ? 'GPS Đang Tắt' : 'GPS is Off',
    message: _locationDisabledMessage(isVi: isVi, isIOS: isIOS),
    isVi: isVi,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    launcher: Geolocator.openLocationSettings,
  ),
  'location_disabled_with_steps' => _settingsOrRetrySpec(
    title: isVi ? 'GPS Đang Tắt' : 'GPS is Off',
    message: _locationDisabledMessage(isVi: isVi, isIOS: isIOS),
    isVi: isVi,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    launcher: Geolocator.openLocationSettings,
    onStartWithSteps: onStartWithSteps,
  ),
  'permission_denied' || 'permission_denied_forever' => _locationPermissionSpec(
    blocked: code == 'permission_denied_forever',
    isVi: isVi,
    isIOS: isIOS,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
  ),
  'permission_denied_with_steps' ||
  'permission_denied_forever_with_steps' => _locationPermissionSpec(
    blocked: code == 'permission_denied_forever_with_steps',
    isVi: isVi,
    isIOS: isIOS,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    onStartWithSteps: onStartWithSteps,
  ),
  'activity_permission_denied' => _motionDeniedSpec(
    isVi: isVi,
    onRetry: onRetry,
  ),
  'activity_permission_denied_forever' => _settingsOrRetrySpec(
    title: isVi ? 'Cần Quyền Cảm Biến Bước' : 'Motion Permission Needed',
    message: _motionForeverMessage(isVi: isVi, isIOS: isIOS),
    isVi: isVi,
    onRetry: onRetry,
    onOpenSettings: onOpenSettings,
    launcher: openAppSettings,
  ),
  'gps_startup_lock_failed' => _gpsLockFailedSpec(
    isVi: isVi,
    onRetry: onRetry,
    onStartWithSteps: onStartWithSteps,
  ),
  _ => RecordStartErrorSpec(
    title: isVi ? 'Không Thể Bắt Đầu' : 'Could Not Start',
    message: isVi
        ? 'Đã xảy ra sự cố khi chuẩn bị cảm biến. Vui lòng kiểm tra lại quyền và thử lại.'
        : 'An issue occurred while preparing sensors. Please check permissions and try again.',
    actionLabel: isVi ? 'Đóng' : 'Back',
    onAction: () async => onExitScreen(),
  ),
};
