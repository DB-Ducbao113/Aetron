import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

String resolveRecordActivityLabel(String activityType, {required bool isVi}) =>
    switch (activityType.toLowerCase()) {
      'cycling' => isVi ? 'Đang đạp xe' : 'Cycling',
      'running' => isVi ? 'Đang chạy bộ' : 'Running',
      'walking' => isVi ? 'Đang đi bộ' : 'Walking',
      _ => isVi ? 'Đang tập luyện' : 'Workout',
    };

String resolveShortRecordSourceLabel({
  required String source,
  required bool isGpsWeak,
  required bool isVi,
}) {
  if (source == 'step_fallback') {
    return isVi ? 'Bước chân' : 'Steps';
  }
  if (source == 'unavailable') {
    return isVi ? 'Chưa đo' : 'No distance';
  }
  if (isGpsWeak) {
    return isVi ? 'GPS yếu' : 'Weak GPS';
  }
  return 'GPS';
}

String _environmentPrefix(String hint, {required bool isVi}) =>
    switch (hint.trim().toLowerCase()) {
      'outdoor' => isVi ? 'Ngoài trời' : 'Outdoor',
      'indoor' => isVi ? 'Trong nhà' : 'Indoor',
      _ => isVi ? 'Chưa rõ' : 'Detecting',
    };

BladeIconName? resolveRecordEnvironmentIcon({
  required String? environmentHint,
  required bool isPaused,
  required bool isAutoPaused,
}) {
  if (environmentHint == null || isPaused || isAutoPaused) {
    return null;
  }
  return switch (environmentHint.trim().toLowerCase()) {
    'outdoor' => BladeIconName.sun,
    'indoor' => BladeIconName.home,
    _ => BladeIconName.pulse,
  };
}

String _pausedStatusText({
  required bool isVi,
  required int? pausedCountdownSeconds,
}) {
  final base = isVi ? 'Tạm dừng' : 'Paused';
  if (pausedCountdownSeconds == null || pausedCountdownSeconds <= 0) {
    return base;
  }
  return '$base ${WorkoutFormatters.formatElapsedClock(pausedCountdownSeconds)}';
}

String resolveRecordTopStatusText({
  required String activityType,
  required String source,
  required String? environmentHint,
  required bool isPaused,
  required bool isAutoPaused,
  required bool isGpsWeak,
  required bool isVi,
  required int? pausedCountdownSeconds,
}) {
  if (isAutoPaused) {
    return isVi ? 'Tự động dừng' : 'Auto-paused';
  }
  if (isPaused) {
    return _pausedStatusText(
      isVi: isVi,
      pausedCountdownSeconds: pausedCountdownSeconds,
    );
  }
  if (environmentHint != null) {
    final prefix = _environmentPrefix(environmentHint, isVi: isVi);
    final shortSource = resolveShortRecordSourceLabel(
      source: source,
      isGpsWeak: isGpsWeak,
      isVi: isVi,
    );
    return '$prefix · $shortSource';
  }
  return resolveRecordActivityLabel(activityType, isVi: isVi);
}

Color resolveRecordSourceColor({
  required String source,
  required bool isOutdoor,
  required bool isGpsWeak,
  required KineticColors colors,
  required bool highContrast,
}) {
  if (source == 'unavailable' || !isOutdoor) {
    return colors.textSecondary;
  }
  if (isGpsWeak) {
    return resolveRecordWarningInk(colors, highContrast: highContrast);
  }
  return colors.primary;
}
