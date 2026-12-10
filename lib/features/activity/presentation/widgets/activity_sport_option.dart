import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/foundation.dart' show immutable;

@immutable
class ActivitySportOption {
  const ActivitySportOption({
    required this.type,
    required this.nameVi,
    required this.nameEn,
    required this.icon,
    required this.requireGps,
  });

  final String type;
  final String nameVi;
  final String nameEn;
  final BladeIconName icon;
  final bool requireGps;

  String label({required bool isVi}) => isVi ? nameVi : nameEn;
}

const List<ActivitySportOption> kActivitySportOptions = [
  ActivitySportOption(
    type: 'running',
    nameVi: 'Chạy bộ',
    nameEn: 'Running',
    icon: BladeIconName.run,
    requireGps: true,
  ),
  ActivitySportOption(
    type: 'cycling',
    nameVi: 'Đạp xe',
    nameEn: 'Cycling',
    icon: BladeIconName.bike,
    requireGps: true,
  ),
  ActivitySportOption(
    type: 'walking',
    nameVi: 'Đi bộ',
    nameEn: 'Walking',
    icon: BladeIconName.walk,
    requireGps: true,
  ),
];

ActivitySportOption activityOptionFor(String type) {
  for (final option in kActivitySportOptions) {
    if (option.type == type) {
      return option;
    }
  }
  return kActivitySportOptions.first;
}

String activityStartLabel(String type, {required bool isVi}) => switch (type) {
  'cycling' => isVi ? 'Bắt đầu đạp xe' : 'Start Cycling',
  'walking' => isVi ? 'Bắt đầu đi bộ' : 'Start Walking',
  _ => isVi ? 'Bắt đầu chạy bộ' : 'Start Running',
};

String activityTopPillLabel(
  ActivitySportOption option, {
  required bool isVi,
  required bool compact,
}) {
  final base = option.label(isVi: isVi);
  if (compact) {
    return base;
  }
  if (option.type == 'cycling') {
    return isVi ? '$base · Chỉ GPS' : '$base · GPS only';
  }
  return isVi ? '$base · Tự động' : '$base · Auto';
}

String activityGpsBadgeLabel({
  required bool isVi,
  required bool checking,
  required bool ready,
  required double? accuracyMeters,
}) {
  if (checking) {
    return isVi ? 'Đang dò GPS' : 'Locating GPS';
  }
  if (ready) {
    final acc = accuracyMeters;
    if (acc != null && acc > 0 && acc < 100) {
      final rounded = acc.round();
      return isVi ? 'GPS tốt • ${rounded}m' : 'GPS ready • ${rounded}m';
    }
    return isVi ? 'GPS sẵn sàng' : 'GPS ready';
  }
  return isVi ? 'Bật GPS' : 'Enable GPS';
}
