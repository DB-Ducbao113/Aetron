import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/shared/formatters/workout_formatters.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

final RegExp _kNumberPattern = RegExp(r'\d+(?:\.\d+)?');
final RegExp _kPaceClockPattern = RegExp(r'(\d+):(\d{2})');

String formatProgramLevel(StructuredRunningProgram program, bool isVi) =>
    switch (program.id) {
      'couch_to_5k' => isVi ? 'Người mới' : 'Beginner',
      'easy_base_run' => isVi ? 'Phục hồi' : 'Recovery',
      'pace_builder_10k' => isVi ? 'Trung cấp' : 'Intermediate',
      'speed_intervals' => isVi ? 'Tốc độ' : 'Speedwork',
      _ => isVi ? 'Chạy bộ' : 'Running',
    };

String formatProgramDistance(
  StructuredRunningProgram program, {
  bool useMetric = true,
}) {
  final raw = program.targetDistance.replaceAll(' Total', '').trim();
  final values = _kNumberPattern
      .allMatches(raw)
      .map((match) => double.tryParse(match.group(0) ?? ''))
      .whereType<double>()
      .where((km) => km.isFinite && km >= 0)
      .toList(growable: false);
  if (values.isEmpty) {
    return raw;
  }
  final unit = WorkoutFormatters.distanceUnitLabel(useMetric: useMetric);
  final formatted = values
      .map(
        (km) =>
            (useMetric ? km : WorkoutFormatters.kmToMi(km)).toStringAsFixed(1),
      )
      .join('–');
  return '$formatted $unit';
}

String formatPaceClock(double secPerKm, {required bool useMetric}) {
  if (!secPerKm.isFinite || secPerKm <= 0) {
    return '--';
  }
  final adjusted = useMetric
      ? secPerKm
      : secPerKm * WorkoutFormatters.kKmPerMile;
  if (!adjusted.isFinite || adjusted <= 0) {
    return '--';
  }
  final totalSeconds = adjusted.round().clamp(0, 5999);
  if (totalSeconds <= 0) {
    return '--';
  }
  final minutes = totalSeconds ~/ 60;
  final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}

String formatStepPaceRange(ProgramStep step, {required bool useMetric}) {
  final minSec = step.targetPaceMinSecKm;
  final maxSec = step.targetPaceMaxSecKm;
  final unit = useMetric ? '/km' : '/mi';
  final hasValidRange =
      minSec != null &&
      maxSec != null &&
      minSec.isFinite &&
      maxSec.isFinite &&
      minSec > 0 &&
      maxSec > 0;
  if (hasValidRange) {
    final low = formatPaceClock(minSec, useMetric: useMetric);
    final high = formatPaceClock(maxSec, useMetric: useMetric);
    if (low != '--' && high != '--') {
      return '$low–$high $unit';
    }
  }
  return _convertPaceText(step.targetPaceDisplay, useMetric: useMetric);
}

String formatProgramPace(
  StructuredRunningProgram program, {
  bool useMetric = true,
}) => _convertPaceText(program.targetPace, useMetric: useMetric);

String _convertPaceText(String raw, {required bool useMetric}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return '--';
  }
  final matches = _kPaceClockPattern
      .allMatches(trimmed)
      .toList(growable: false);
  final unit = useMetric ? '/km' : '/mi';
  if (matches.isEmpty) {
    return '--';
  }
  final parts = <String>[];
  for (final match in matches) {
    final mins = int.tryParse(match.group(1) ?? '') ?? 0;
    final secs = int.tryParse(match.group(2) ?? '') ?? 0;
    final clock = formatPaceClock(
      (mins * 60 + secs).toDouble(),
      useMetric: useMetric,
    );
    if (clock == '--') {
      return '--';
    }
    parts.add(clock);
  }
  return '${parts.join('–')} $unit';
}

String formatProgramZone(StructuredRunningProgram program) =>
    switch (program.id) {
      'couch_to_5k' || 'easy_base_run' => 'Zone 2',
      'pace_builder_10k' => 'Zone 3',
      'speed_intervals' => 'Zone 4–5',
      _ => program.targetZone,
    };

String formatProgramMinutes(int totalSeconds, {required bool isVi}) {
  final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
  final minutes = (safeSeconds / 60).round();
  return '$minutes ${isVi ? 'phút' : 'min'}';
}

String formatCompactStepClock(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final mins = safe ~/ 60;
  final rem = (safe % 60).toString().padLeft(2, '0');
  return '$mins:$rem';
}

String stripProgramTrailingArrow(String raw) => raw.replaceAll('→', '').trim();

StructuredRunningProgram? findProgramById(
  List<StructuredRunningProgram> catalog,
  String? id,
) {
  if (id == null || id.isEmpty) {
    return null;
  }
  for (final item in catalog) {
    if (item.id == id) {
      return item;
    }
  }
  return null;
}

Route<T> buildProgramAdaptiveRoute<T>(
  BuildContext context,
  WidgetBuilder builder,
) => buildKineticAdaptiveRoute<T>(context, builder);
