import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'schema/local_gps_point.dart';
import 'schema/local_step_interval.dart';

/// Recovery finalizes the last checkpoint, while later raw rows remain archived.
final class WorkoutEvidenceWindow {
  WorkoutEvidenceWindow(WorkoutSession session) {
    final metadata = ScientificResultMetadata.decode(
      session.routeMatchMetricsJson,
    );
    final summary = metadata['client_research_summary'];
    final audit = {
      if (summary is Map && summary['audit'] is Map) ...summary['audit'] as Map,
      ...metadata,
    };
    if (audit['recording_recovered'] == true) {
      final boundary = audit['checkpoint_evidence'];
      if (boundary is Map && boundary['version'] == 1) {
        _maxGpsId = boundary['gps_max_local_id'] as int;
        _maxStepId = boundary['step_max_local_id'] as int;
        _gpsIdentities = (boundary['gps'] as List)
            .map(
              (row) => (
                row[0] as int,
                (row[1] as num).toDouble(),
                (row[2] as num).toDouble(),
              ),
            )
            .toSet();
        _stepIdentities = (boundary['steps'] as List)
            .map(
              (row) => (
                row[0] as int,
                row[1] as int,
                row[2] as int,
                row[3] as String?,
              ),
            )
            .toSet();
        return;
      }
      final rawCutoff = audit['raw_evidence_cutoff'];
      final parsed = rawCutoff is String ? DateTime.tryParse(rawCutoff) : null;
      _cutoff = parsed != null && parsed.isBefore(session.endedAt)
          ? parsed
          : session.endedAt;
    }
  }
  DateTime? _cutoff;
  int? _maxGpsId;
  int? _maxStepId;
  Set<(int, double, double)>? _gpsIdentities;
  Set<(int, int, int, String?)>? _stepIdentities;
  bool includesGps(LocalGPSPoint point) {
    if (_maxGpsId != null) {
      return point.id <= _maxGpsId! &&
          _gpsIdentities!.contains((
            point.timestamp.microsecondsSinceEpoch,
            point.latitude,
            point.longitude,
          ));
    }
    final cutoff = _cutoff;
    return cutoff == null ||
        (!point.timestamp.isAfter(cutoff) &&
            !(point.receivedAt?.isAfter(cutoff) ?? false));
  }

  bool includesSteps(LocalStepInterval interval) => _maxStepId != null
      ? interval.id <= _maxStepId! &&
            _stepIdentities!.contains((
              interval.intervalStart.microsecondsSinceEpoch,
              interval.intervalEnd.microsecondsSinceEpoch,
              interval.stepsCount,
              interval.deviceSource,
            ))
      : _cutoff == null || !interval.intervalEnd.isAfter(_cutoff!);
}
