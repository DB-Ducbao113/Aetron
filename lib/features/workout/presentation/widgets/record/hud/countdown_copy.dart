import 'package:flutter/foundation.dart';

@immutable
class CountdownCopySpec {
  const CountdownCopySpec({
    required this.statusText,
    required this.subText,
    required this.announcement,
    required this.skipLabel,
    required this.preparingLabel,
    required this.skipSemanticLabel,
  });

  final String statusText;
  final String subText;
  final String announcement;
  final String skipLabel;
  final String preparingLabel;
  final String skipSemanticLabel;
}

const Map<int, (String, String)> _kCountdownVi = {
  3: ('Chuẩn bị', 'Hít thở đều và sẵn sàng xuất phát.'),
  2: ('Sẵn sàng', 'Cảm biến đã sẵn sàng.'),
  1: ('Xuất phát', 'Bắt đầu trong 1 giây.'),
};

const Map<int, (String, String)> _kCountdownEn = {
  3: ('Get ready', 'Take a steady breath and get ready.'),
  2: ('Steady', 'Sensors are ready.'),
  1: ('Set', 'Starting in 1 second.'),
};

(String, String) _resolveTickText({
  required int countdown,
  required bool isLockingGps,
  required bool isVi,
}) {
  if (isLockingGps) {
    return isVi
        ? ('Đang kết nối GPS', 'Đang xác định vị trí...')
        : ('Connecting GPS', 'Acquiring satellite signal...');
  }
  final fallback = isVi
      ? ('Bắt đầu', 'Chúc bạn buổi tập hiệu quả.')
      : ('Start', 'Have a great workout.');
  final table = isVi ? _kCountdownVi : _kCountdownEn;
  return table[countdown] ?? fallback;
}

CountdownCopySpec resolveCountdownCopy({
  required int countdown,
  required bool isLockingGps,
  required bool isVi,
}) {
  final (status, sub) = _resolveTickText(
    countdown: countdown,
    isLockingGps: isLockingGps,
    isVi: isVi,
  );
  final announceNumber = !isLockingGps && countdown > 0;
  return CountdownCopySpec(
    statusText: status,
    subText: sub,
    announcement: announceNumber ? '$countdown' : status,
    skipLabel: isVi ? 'Bỏ qua' : 'Skip',
    preparingLabel: isVi ? 'Đang chuẩn bị cảm biến...' : 'Preparing sensors...',
    skipSemanticLabel: isVi
        ? 'Bỏ qua đếm ngược, bắt đầu ngay'
        : 'Skip countdown, start now',
  );
}
