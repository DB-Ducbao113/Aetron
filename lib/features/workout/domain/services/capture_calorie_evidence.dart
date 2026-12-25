import 'dart:math' as math;

import '../models/measurement_coverage_contract.dart';

const captureCalorieScope = 'accepted_capture_edges_under_tick_budget_v1';
const nativeCalorieScope = 'supported_step_intervals_only';

/// Validates the additive capture disclosure without changing the original audit.
bool captureCalorieEvidenceValid(
  Map audit,
  MeasurementCoverage? coverage,
  double? distanceKm,
) {
  final scope = audit['calorie_scope'];
  if (scope == nativeCalorieScope) {
    final distance = audit['calorie_supported_step_distance_m'];
    final moving = audit['calorie_supported_step_moving_ms'];
    final stepDistance = audit['step_distance_m'];
    final snapshot = audit['adaptive_tracking'];
    return !audit.containsKey('calorie_evidence') &&
        snapshot is Map &&
        snapshot['calories_available'] == true &&
        coverage != null &&
        distance is num &&
        distance.isFinite &&
        distance > 0 &&
        stepDistance is num &&
        stepDistance.isFinite &&
        distance <= stepDistance &&
        distanceKm != null &&
        distanceKm.isFinite &&
        distance <= distanceKm * 1000 + 1e-9 &&
        moving is int &&
        moving > 0 &&
        moving <= coverage.supportedMovingMs &&
        moving <= kMeasurementMaxSafeInteger &&
        coverage.movingSupportSources.contains(
          MovingSupportSource.nativePedometerGait,
        ) &&
        coverage.energyBasis == EnergyBasis.grossCompendium2024_1kcalPerKgH &&
        coverage.weightKgUsed != null &&
        (coverage.metricAvailability.calories ==
                MetricAvailabilityStatus.available ||
            coverage.metricAvailability.calories ==
                MetricAvailabilityStatus.partialEstimate) &&
        coverage.clockBasis.captureClockMapping ==
            CaptureClockMapping.compatibleUtcWall &&
        !coverage.clockBasis.wallClockReversalObserved;
  }
  if (scope != captureCalorieScope && !audit.containsKey('calorie_evidence')) {
    return true;
  }
  final evidence = audit['calorie_evidence'];
  if (scope != captureCalorieScope || evidence is! Map || coverage == null) {
    return false;
  }
  final duration = evidence['capture_duration_us'];
  final count = evidence['selected_edge_count'];
  final moving = audit['calorie_supported_gps_moving_ms'];
  final distance = audit['calorie_supported_gps_distance_m'];
  final stepDistance = audit['step_distance_m'];
  final snapshot = audit['adaptive_tracking'];
  bool safeInt(Object? value) =>
      value is num &&
      value.isFinite &&
      value > 0 &&
      value <= kMeasurementMaxSafeInteger &&
      value == value.truncateToDouble();
  if (evidence['version'] is! num ||
      evidence['version'] != 1 ||
      evidence['basis'] !=
          'accepted_capture_edges_corroborated_by_positive_timer_events' ||
      evidence['selection'] !=
          'chronological_whole_edge_under_supported_moving_budget' ||
      !safeInt(duration) ||
      (duration as num) < 1000 ||
      !safeInt(count) ||
      !safeInt(moving) ||
      duration ~/ 1000 != moving ||
      duration > coverage.supportedMovingMs * 1000 ||
      distance is! num ||
      !distance.isFinite ||
      distance <= 0 ||
      distanceKm == null ||
      !distanceKm.isFinite ||
      distanceKm <= 0 ||
      distance >
          distanceKm * 1000 +
              5e-14 * math.max(distance.toDouble(), distanceKm * 1000) ||
      stepDistance is! num ||
      !stepDistance.isFinite ||
      stepDistance != 0 ||
      snapshot is! Map ||
      snapshot['calories_available'] != true ||
      coverage.metricAvailability.calories !=
          MetricAvailabilityStatus.partialEstimate ||
      coverage.energyBasis != EnergyBasis.grossCompendium2024_1kcalPerKgH ||
      coverage.weightProvenance != WeightProvenance.userProfile ||
      coverage.movingSupportSources.length != 1 ||
      coverage.movingSupportSources.single !=
          MovingSupportSource.gpsAcceptedEdgeTicks ||
      coverage.clockBasis.captureClockMapping !=
          CaptureClockMapping.compatibleUtcWall ||
      coverage.clockBasis.wallClockReversalObserved) {
    return false;
  }
  return true;
}
