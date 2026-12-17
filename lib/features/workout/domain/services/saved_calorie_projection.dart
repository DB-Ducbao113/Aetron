import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import '../models/measurement_coverage_contract.dart';
import 'capture_calorie_evidence.dart';
import 'workout_metrics_calculator.dart';

/// A read result; never a replacement for the saved entity or credit contract.
class SavedCalorieProjection {
  const SavedCalorieProjection({
    required this.kcal,
    this.calculation,
    this.sourceMetres = 0,
    this.sourceMovingMs = 0,
    this.weightKg,
    this.sources = const [],
    this.reason = 'legacy_evidence_absent',
  });

  static const calculationVersion = 'saved_selected_source_compendium_v1';
  final double? kcal;
  final CalorieComputationResult? calculation;
  final double sourceMetres;
  final int sourceMovingMs;
  final double? weightKg;
  final List<({MovingSupportSource source, double metres, int movingMs})>
  sources;
  final String reason;
  bool get recomputed => calculation != null;
  bool? get lessThanOne {
    final current = calculation;
    if (current != null) {
      return current.unroundedKcal > 0 && current.unroundedKcal < 1;
    }
    final stored = kcal;
    return stored != null && stored > 0 && stored < 1 ? true : null;
  }

  static SavedCalorieProjection resolve({
    required String sessionId,
    required String activityType,
    required double storedKcal,
    required double distanceKm,
    required int durationSec,
    required MeasurementCoverageResolution resolution,
    required Map outer,
    required Map audit,
  }) {
    final c = resolution.coverage;
    final availability = c?.metricAvailability.calories;
    if (resolution.isMalformed ||
        availability == MetricAvailabilityStatus.unavailable ||
        availability == MetricAvailabilityStatus.notApplicable ||
        !storedKcal.isFinite ||
        storedKcal < 0 ||
        !captureCalorieEvidenceValid(outer, c, distanceKm) ||
        !captureCalorieEvidenceValid(audit, c, distanceKm)) {
      return const SavedCalorieProjection(kcal: null, reason: 'unavailable');
    }
    SavedCalorieProjection fallback(String reason) =>
        SavedCalorieProjection(kcal: storedKcal, reason: reason);
    final hasGps =
        audit.containsKey('calorie_supported_gps_distance_m') ||
        audit.containsKey('calorie_supported_gps_moving_ms');
    final hasNative =
        audit.containsKey('calorie_supported_step_distance_m') ||
        audit.containsKey('calorie_supported_step_moving_ms');
    if (!hasGps && !hasNative) return fallback('legacy_evidence_absent');
    final decision = outer['achievement_eligibility'];
    if (decision is Map &&
        decision['authority'] == 'server' &&
        {'invalid', 'unverified'}.contains(decision['status'])) {
      return fallback('selected_evidence_ineligible');
    }
    final type = activityType.toLowerCase();
    final weight = c?.weightKgUsed;
    final snapshot = audit['adaptive_tracking'];
    if (c == null ||
        !resolution.isValid ||
        !{'walking', 'running', 'cycling'}.contains(type) ||
        !distanceKm.isFinite ||
        distanceKm <= 0 ||
        weight == null ||
        !weight.isFinite ||
        weight <= 0 ||
        weight > kMeasurementMaxWeightKg ||
        c.weightProvenance != WeightProvenance.userProfile ||
        c.energyBasis != EnergyBasis.grossCompendium2024_1kcalPerKgH ||
        c.clockBasis.captureClockMapping !=
            CaptureClockMapping.compatibleUtcWall ||
        c.clockBasis.wallClockReversalObserved ||
        c.supportedMovingMs <= 0 ||
        c.supportedMovingMs > c.elapsedActiveMs ||
        snapshot is! Map ||
        snapshot['calories_available'] != true ||
        snapshot['session_id'] != sessionId ||
        snapshot['activity_type'] != type ||
        !_snapshotSafe(snapshot) ||
        (type == 'cycling' && hasNative)) {
      return fallback('selected_evidence_invalid');
    }
    final scope = audit['calorie_scope'];
    final recognizedScope = switch ((hasGps, hasNative)) {
      (true, true) => scope == null && !audit.containsKey('calorie_evidence'),
      (true, false) =>
        scope == 'supported_gps_edges_only' || scope == captureCalorieScope,
      (false, true) => scope == nativeCalorieScope,
      _ => false,
    };
    if (!recognizedScope) return fallback('selected_scope_invalid');
    double metres = 0;
    int movingMs = 0;
    final sources =
        <({MovingSupportSource source, double metres, int movingMs})>[];
    for (final (present, key, source, boundKey) in [
      (
        hasGps,
        'gps',
        MovingSupportSource.gpsAcceptedEdgeTicks,
        'gps_live_distance_m',
      ),
      (
        hasNative,
        'step',
        MovingSupportSource.nativePedometerGait,
        'step_distance_m',
      ),
    ]) {
      if (!present) continue;
      final distance = audit['calorie_supported_${key}_distance_m'];
      final moving = audit['calorie_supported_${key}_moving_ms'];
      final bound = audit[boundKey];
      final ledgerSource = key == 'gps' ? 'gps' : 'motion';
      final ledgerMetres = (snapshot['intervals'] as List)
          .where((interval) => (interval as Map)['source'] == ledgerSource)
          .fold(
            0.0,
            (total, interval) =>
                total + ((interval as Map)['meters'] as num).toDouble(),
          );
      if (!c.movingSupportSources.contains(source) ||
          distance is! num ||
          !distance.isFinite ||
          distance <= 0 ||
          !_positiveInt(moving) ||
          bound is! num ||
          !bound.isFinite ||
          bound <= 0 ||
          distance > bound + math.max(1e-9, bound.abs() * 1e-12) ||
          distance >
              ledgerMetres + math.max(1e-9, ledgerMetres.abs() * 1e-12)) {
        return fallback('selected_source_invalid');
      }
      metres += distance.toDouble();
      movingMs += (moving as num).toInt();
      sources.add((
        source: source,
        metres: distance.toDouble(),
        movingMs: moving.toInt(),
      ));
    }
    if (!metres.isFinite ||
        metres >
            distanceKm * 1000 + math.max(1e-9, distanceKm * 1000 * 1e-12) ||
        movingMs > c.supportedMovingMs ||
        movingMs > c.elapsedActiveMs) {
      return fallback('selected_bounds_invalid');
    }
    // The Compendium path reads only saved mass; no current profile is consulted.
    final epoch = DateTime.utc(1970);
    final profile = UserProfile(
      id: '',
      userId: '',
      weightKg: weight,
      heightCm: 0,
      gender: '',
      createdAt: epoch,
      updatedAt: epoch,
    );
    final calculation = WorkoutMetricsCalculator.computeCaloriesWithProvenance(
      profile: profile,
      activityType: type,
      distanceMeters: metres,
      durationSec: durationSec,
      elapsedActiveMs: c.elapsedActiveMs,
      supportedMovingMs: movingMs,
    );
    if (calculation.metCode == null ||
        calculation.metValue == null ||
        !calculation.unroundedKcal.isFinite ||
        calculation.unroundedKcal <= 0) {
      return fallback('calculation_unavailable');
    }
    return SavedCalorieProjection(
      kcal: calculation.kcal.toDouble(),
      calculation: calculation,
      sourceMetres: metres,
      sourceMovingMs: movingMs,
      weightKg: weight,
      sources: List.unmodifiable(sources),
      reason: 'recomputed',
    );
  }
}

bool _positiveInt(Object? value) =>
    value is num &&
    value.isFinite &&
    value > 0 &&
    value <= kMeasurementMaxSafeInteger &&
    value == value.truncateToDouble();

bool _nonNegativeInt(Object? value) => value == 0 || _positiveInt(value);

// Validate saved ownership barriers; never infer new energy spans from them.
bool _snapshotSafe(Map snapshot) {
  if (snapshot['version'] != 1 ||
      snapshot['validation_version'] != 1 ||
      !_positiveInt(snapshot['end_us'])) {
    return false;
  }
  final epochs = snapshot['epochs'];
  final intervals = snapshot['intervals'];
  if (epochs is! List ||
      epochs.isEmpty ||
      intervals is! List ||
      intervals.isEmpty) {
    return false;
  }
  num epochEnd = 0;
  for (final epoch in epochs) {
    if (epoch is! Map ||
        !_nonNegativeInt(epoch['start_us']) ||
        !_nonNegativeInt(epoch['end_us']) ||
        epoch['start_us'] != epochEnd ||
        (epoch['end_us'] as num) < epochEnd ||
        epoch['paused'] is! bool ||
        !{'gps', 'motion', 'unavailable'}.contains(epoch['source'])) {
      return false;
    }
    epochEnd = epoch['end_us'] as num;
  }
  if (epochEnd != snapshot['end_us']) return false;
  num previousEnd = 0;
  for (final interval in intervals) {
    if (interval is! Map ||
        !_nonNegativeInt(interval['start_us']) ||
        !_positiveInt(interval['end_us']) ||
        !_nonNegativeInt(interval['epoch']) ||
        interval['epoch'] >= epochs.length ||
        interval['start_us'] < previousEnd ||
        interval['end_us'] <= interval['start_us'] ||
        interval['meters'] is! num ||
        !(interval['meters'] as num).isFinite ||
        interval['meters'] <= 0 ||
        !{'gps', 'motion'}.contains(interval['source']) ||
        (interval.containsKey('received_at_us') &&
            (!_positiveInt(interval['received_at_us']) ||
                interval['received_at_us'] < interval['end_us']))) {
      return false;
    }
    final epoch = epochs[(interval['epoch'] as num).toInt()] as Map;
    if (epoch['paused'] != false ||
        epoch['source'] != interval['source'] ||
        interval['start_us'] < epoch['start_us'] ||
        interval['end_us'] > epoch['end_us']) {
      return false;
    }
    previousEnd = interval['end_us'] as num;
  }
  return true;
}
