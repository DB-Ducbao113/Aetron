import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/record_hud_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

@immutable
class GuidedPaceFeedback {
  const GuidedPaceFeedback({
    required this.label,
    required this.accentColor,
    required this.icon,
  });

  final String label;
  final Color accentColor;
  final BladeIconName icon;
}

bool _isUsablePace(double pace) =>
    pace.isFinite && pace > 0.0 && pace <= 1200.0;

bool _hasFiniteTargetRange(double? minPace, double? maxPace) =>
    minPace != null && maxPace != null && minPace.isFinite && maxPace.isFinite;

String _pickLabel(bool isVi, String vi, String en) => isVi ? vi : en;

GuidedPaceFeedback evaluateGuidedPace({
  required ProgramStep step,
  required double currentPaceSecKm,
  required bool isVi,
  required KineticColors colors,
  required bool highContrast,
}) {
  if (!_isUsablePace(currentPaceSecKm)) {
    return GuidedPaceFeedback(
      label: _pickLabel(isVi, 'Đang bắt nhịp độ', 'Acquiring pace'),
      accentColor: colors.primary,
      icon: BladeIconName.pulse,
    );
  }
  final minPace = step.targetPaceMinSecKm;
  final maxPace = step.targetPaceMaxSecKm;
  if (!_hasFiniteTargetRange(minPace, maxPace)) {
    return GuidedPaceFeedback(
      label: _pickLabel(isVi, 'Duy trì đều', 'Keep steady'),
      accentColor: colors.primary,
      icon: BladeIconName.check,
    );
  }
  if (currentPaceSecKm < minPace! - 30.0) {
    return GuidedPaceFeedback(
      label: _pickLabel(isVi, 'Chậm lại', 'Slow down'),
      accentColor: resolveRecordDangerInk(colors, highContrast: highContrast),
      icon: BladeIconName.pause,
    );
  }
  if (currentPaceSecKm > maxPace! + 45.0) {
    return GuidedPaceFeedback(
      label: _pickLabel(isVi, 'Tăng tốc', 'Speed up'),
      accentColor: resolveRecordWarningInk(colors, highContrast: highContrast),
      icon: BladeIconName.bolt,
    );
  }
  return GuidedPaceFeedback(
    label: _pickLabel(isVi, 'Đúng nhịp', 'On target'),
    accentColor: resolveRecordSuccessInk(colors, highContrast: highContrast),
    icon: BladeIconName.check,
  );
}
