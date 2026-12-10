import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/indoor_outdoor_state.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_sensor_snapshot.dart';
import 'package:fitness_exercise_application/features/iod/presentation/widgets/iod_ground_truth_sheet.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

@immutable
class IodToneSpec {
  const IodToneSpec({
    required this.accent,
    required this.surface,
    required this.border,
    required this.icon,
  });

  final Color accent;
  final Color surface;
  final Color border;
  final BladeIconName icon;
}

IodToneSpec _tone({
  required bool isDark,
  required bool highContrast,
  required Color lightAccent,
  required Color lightHcAccent,
  required Color lightSurface,
  required Color darkAccent,
  required Color darkHcAccent,
  required Color darkSurface,
  required BladeIconName icon,
}) {
  final Color accent;
  if (isDark) {
    accent = highContrast ? darkHcAccent : darkAccent;
  } else {
    accent = highContrast ? lightHcAccent : lightAccent;
  }
  final surface = isDark ? darkSurface : lightSurface;
  final border = highContrast ? accent : accent.withValues(alpha: 0.58);
  return IodToneSpec(
    accent: accent,
    surface: surface,
    border: border,
    icon: icon,
  );
}

IodToneSpec iodStateTone(
  IndoorOutdoorState state,
  KineticColors colors, {
  required bool highContrast,
}) => switch (state) {
  IndoorOutdoorState.outdoor => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF166534),
    lightHcAccent: const Color(0xFF14532D),
    lightSurface: const Color(0xFFDCFCE7),
    darkAccent: const Color(0xFF4ADE80),
    darkHcAccent: const Color(0xFF86EFAC),
    darkSurface: const Color(0xFF102A1A),
    icon: BladeIconName.sun,
  ),
  IndoorOutdoorState.indoor => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF0E58BE),
    lightHcAccent: const Color(0xFF093E8A),
    lightSurface: const Color(0xFFEAF3FF),
    darkAccent: const Color(0xFF93BFFF),
    darkHcAccent: const Color(0xFFB8D6FF),
    darkSurface: const Color(0xFF16283E),
    icon: BladeIconName.home,
  ),
  IndoorOutdoorState.transition => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF92400E),
    lightHcAccent: const Color(0xFF78350F),
    lightSurface: const Color(0xFFFEF3C7),
    darkAccent: const Color(0xFFEFCB82),
    darkHcAccent: const Color(0xFFF6DB9E),
    darkSurface: const Color(0xFF2D281C),
    icon: BladeIconName.logout,
  ),
  IndoorOutdoorState.unknown => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF475769),
    lightHcAccent: const Color(0xFF2C3B4D),
    lightSurface: const Color(0xFFE5ECF6),
    darkAccent: const Color(0xFFB1C0D1),
    darkHcAccent: const Color(0xFFDCE6F2),
    darkSurface: const Color(0xFF213245),
    icon: BladeIconName.help,
  ),
};

IodToneSpec iodGroundTruthTone(
  GroundTruthEnvironment env,
  KineticColors colors, {
  required bool highContrast,
}) => switch (env) {
  GroundTruthEnvironment.indoor => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF0E58BE),
    lightHcAccent: const Color(0xFF093E8A),
    lightSurface: const Color(0xFFDDE8F6),
    darkAccent: const Color(0xFF93BFFF),
    darkHcAccent: const Color(0xFFB8D6FF),
    darkSurface: const Color(0xFF253850),
    icon: BladeIconName.home,
  ),
  GroundTruthEnvironment.outdoor => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF166534),
    lightHcAccent: const Color(0xFF14532D),
    lightSurface: const Color(0xFFDEE9E3),
    darkAccent: const Color(0xFF4ADE80),
    darkHcAccent: const Color(0xFF86EFAC),
    darkSurface: const Color(0xFF1A3E35),
    icon: BladeIconName.sun,
  ),
  GroundTruthEnvironment.transition => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF92400E),
    lightHcAccent: const Color(0xFF78350F),
    lightSurface: const Color(0xFFF0E4DD),
    darkAccent: const Color(0xFFEFCB82),
    darkHcAccent: const Color(0xFFF6DB9E),
    darkSurface: const Color(0xFF3E3A26),
    icon: BladeIconName.logout,
  ),
  GroundTruthEnvironment.urbanCanyon => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF6D28D9),
    lightHcAccent: const Color(0xFF5B21B6),
    lightSurface: const Color(0xFFEBE1FA),
    darkAccent: const Color(0xFFC4B5FD),
    darkHcAccent: const Color(0xFFDDD6FE),
    darkSurface: const Color(0xFF323854),
    icon: BladeIconName.pin,
  ),
  GroundTruthEnvironment.nearWindow => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF155E75),
    lightHcAccent: const Color(0xFF0E4455),
    lightSurface: const Color(0xFFDEE8EC),
    darkAccent: const Color(0xFF67E8F9),
    darkHcAccent: const Color(0xFFA5F3FC),
    darkSurface: const Color(0xFF1F404E),
    icon: BladeIconName.sunrise,
  ),
  GroundTruthEnvironment.coveredOutdoor => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF115E59),
    lightHcAccent: const Color(0xFF084D47),
    lightSurface: const Color(0xFFDEE8E8),
    darkAccent: const Color(0xFF5EEAD4),
    darkHcAccent: const Color(0xFF99F6E4),
    darkSurface: const Color(0xFF1E4248),
    icon: BladeIconName.shield,
  ),
  GroundTruthEnvironment.stationary => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF9D174D),
    lightHcAccent: const Color(0xFF831843),
    lightSurface: const Color(0xFFF1DFE6),
    darkAccent: const Color(0xFFF9A8D4),
    darkHcAccent: const Color(0xFFFBCFE8),
    darkSurface: const Color(0xFF3F354C),
    icon: BladeIconName.pause,
  ),
  GroundTruthEnvironment.other => _tone(
    isDark: colors.isDark,
    highContrast: highContrast,
    lightAccent: const Color(0xFF475769),
    lightHcAccent: const Color(0xFF2C3B4D),
    lightSurface: const Color(0xFFE5E7EA),
    darkAccent: const Color(0xFFCBD5E1),
    darkHcAccent: const Color(0xFFE2E8F0),
    darkSurface: const Color(0xFF313D4B),
    icon: BladeIconName.more,
  ),
};

IodToneSpec iodQaBannerTone(
  KineticColors colors, {
  required bool highContrast,
}) => _tone(
  isDark: colors.isDark,
  highContrast: highContrast,
  lightAccent: const Color(0xFF92400E),
  lightHcAccent: const Color(0xFF78350F),
  lightSurface: const Color(0xFFFEF3C7),
  darkAccent: const Color(0xFFFDE68A),
  darkHcAccent: const Color(0xFFFEF3C7),
  darkSurface: const Color(0xFF422006),
  icon: BladeIconName.info,
);

IodToneSpec iodGroundTruthTagTone(
  KineticColors colors, {
  required bool highContrast,
}) => _tone(
  isDark: colors.isDark,
  highContrast: highContrast,
  lightAccent: const Color(0xFF7E22CE),
  lightHcAccent: const Color(0xFF581C87),
  lightSurface: const Color(0xFFF3E8FF),
  darkAccent: const Color(0xFFE9D5FF),
  darkHcAccent: const Color(0xFFF3E8FF),
  darkSurface: const Color(0xFF3B1F54),
  icon: BladeIconName.check,
);

String formatFiniteConfidencePct(double confidence) {
  if (!confidence.isFinite) {
    return '—';
  }
  final pct = (confidence.clamp(0.0, 1.0).toDouble() * 100.0).round();
  return '$pct%';
}

List<String> formatIodSensorReadings(IodSensorSnapshot? snapshot) {
  if (snapshot == null) {
    return const <String>[];
  }
  final readings = <String>[];
  final cn0 = snapshot.top4Cn0DbHz;
  if (cn0 != null && cn0.isFinite) {
    readings.add('GNSS ${cn0.round()} dB-Hz');
  }
  final accuracy = snapshot.horizontalAccuracy;
  if (accuracy != null && accuracy.isFinite && accuracy >= 0.0) {
    readings.add('GPS ±${accuracy.round()} m');
  }
  final lux = snapshot.ambientLux;
  if (lux != null && lux.isFinite && lux >= 0.0) {
    readings.add('LUX ${lux.round()} lx');
  }
  final pressure = snapshot.pressureHpa;
  if (pressure != null && pressure.isFinite && pressure > 0.0) {
    readings.add('${pressure.toStringAsFixed(1)} hPa');
  }
  return readings;
}

String resolveIodBadgeDisplayLabel(
  IndoorOutdoorState state, {
  required bool isVi,
}) {
  if (state == IndoorOutdoorState.transition) {
    return isVi ? 'Chuyển tiếp' : 'Transition';
  }
  return state.localizedLabel(isVi);
}

Future<void> openIodGroundTruthSheet(
  BuildContext context, {
  required bool isVi,
}) {
  if (!kIodGroundTruthControlsEnabled) {
    return Future<void>.value();
  }
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
    return Future<void>.value();
  }
  return showKineticGlassSheet<void>(
    context: context,
    builder: (_) => IodGroundTruthSheet(isVi: isVi),
  );
}
