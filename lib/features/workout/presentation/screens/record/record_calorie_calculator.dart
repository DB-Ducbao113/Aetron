import 'dart:math' as math;

import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

/// Pure calorie calculation boundary; knows nothing about Riverpod, timers,
/// record lifecycle, or GPS and step source selection.
abstract interface class RecordCalorieCalculator {
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
  });
}

/// Optional evidence inputs keep replacement calculators source compatible.
abstract interface class RecordCalorieEvidenceCalculator
    implements RecordCalorieCalculator {
  @override
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  });
}

final class StandardRecordCalorieCalculator
    implements RecordCalorieEvidenceCalculator {
  const StandardRecordCalorieCalculator();

  @override
  ({int value, bool available}) calculate({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  }) {
    final result = calculateDisclosure(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      previousCalories: previousCalories,
      coverage: coverage,
      requiresGpsTracking: requiresGpsTracking,
      hasDistanceLedger: hasDistanceLedger,
      weightProvenance: weightProvenance,
      stepDistanceMeters: stepDistanceMeters,
      gpsDistanceMeters: gpsDistanceMeters,
    );
    return (value: result.value, available: result.available);
  }

  ({int value, bool available, bool partial, bool lessThanOne})
  calculateDisclosure({
    required UserProfile profile,
    required String activityType,
    required double distanceMeters,
    required int durationSec,
    required int movingDurationSec,
    required int previousCalories,
    required MotionCoverageSnapshot coverage,
    required bool requiresGpsTracking,
    bool hasDistanceLedger = false,
    WeightProvenance? weightProvenance,
    double stepDistanceMeters = 0,
    double gpsDistanceMeters = 0,
  }) {
    final result = resolveRecordEnergy(
      profile: profile,
      activityType: activityType,
      distanceMeters: distanceMeters,
      durationSec: durationSec,
      movingDurationSec: movingDurationSec,
      coverage: coverage,
      hasDistanceLedger: hasDistanceLedger,
      weightProvenance: weightProvenance,
      stepDistanceMeters: stepDistanceMeters,
      gpsDistanceMeters: gpsDistanceMeters,
    );
    final legacy =
        UserProfile.compendiumDistanceMet(activityType: activityType) == null;
    return (
      value: legacy && !requiresGpsTracking
          ? math.max(previousCalories, result.calculation.kcal)
          : result.calculation.kcal,
      available: result.available,
      partial: result.partial,
      lessThanOne:
          result.available &&
          result.calculation.unroundedKcal > 0 &&
          result.calculation.unroundedKcal < 1,
    );
  }
}

/// Shared live/save selection of whole, exclusively owned energy intervals.
final class RecordEnergyResolution {
  const RecordEnergyResolution({
    required this.calculation,
    required this.alignment,
    required this.available,
    required this.partial,
    this.selectedGps,
    this.selectedNative,
    this.capture,
  });
  final CalorieComputationResult calculation;
  final DistanceTimeAlignment alignment;
  final bool available;
  final bool partial;
  final ({double distanceMeters, int movingMs})? selectedGps;
  final ({double distanceMeters, int movingMs})? selectedNative;
  final ({
    double distanceMeters,
    int movingMs,
    int captureDurationUs,
    int selectedEdgeCount,
  })?
  capture;
}

RecordEnergyResolution resolveRecordEnergy({
  required UserProfile? profile,
  required String activityType,
  required double distanceMeters,
  required int durationSec,
  required int movingDurationSec,
  required MotionCoverageSnapshot coverage,
  required bool hasDistanceLedger,
  required WeightProvenance? weightProvenance,
  required double stepDistanceMeters,
  required double gpsDistanceMeters,
}) {
  final partition = coverage.partition();
  final compendium =
      UserProfile.compendiumDistanceMet(activityType: activityType) != null;
  final sources = coverage.movingIntervalsBySource.entries
      .where((e) => e.value.isNotEmpty)
      .map((e) => e.key)
      .toSet();
  final safeOwnership = [
    distanceMeters,
    stepDistanceMeters,
    gpsDistanceMeters,
  ].every((metres) => metres.isFinite && metres >= 0);
  final safeClock =
      safeOwnership &&
      !coverage.wallClockReversalObserved &&
      partition.conflictingOverlapUs == 0;
  final exclusiveSources = _exclusiveGpsAndNative(coverage);
  final validWeight =
      profile != null &&
      profile.weightKg.isFinite &&
      profile.weightKg > 0 &&
      profile.weightKg <= kMeasurementMaxWeightKg;
  bool same(double a, double b) =>
      a.isFinite &&
      b.isFinite &&
      (a - b).abs() <= math.max(1e-9, math.max(a.abs(), b.abs()) * 1e-12);
  var alignment =
      partition.elapsedActiveMs == 0 ||
          (distanceMeters == 0 && partition.supportedMovingMs == 0)
      ? DistanceTimeAlignment.notApplicable
      : DistanceTimeAlignment.unalignedPartialOrAggregate;
  ({double distanceMeters, int movingMs})? selected;
  ({double distanceMeters, int movingMs})? selectedGps;
  ({double distanceMeters, int movingMs})? selectedNative;
  ({
    double distanceMeters,
    int movingMs,
    int captureDurationUs,
    int selectedEdgeCount,
  })?
  capture;
  var subset = false;
  if (safeClock && partition.supportedMovingMs > 0) {
    final native = coverage.nativeStepEnergySupport;
    final gps = coverage.partialGpsEnergySupport;
    final mixedSupported =
        hasDistanceLedger &&
        activityType.toLowerCase() != 'cycling' &&
        exclusiveSources &&
        sources.length == 2 &&
        sources.contains(MovingSupportSource.gpsAcceptedEdgeTicks) &&
        sources.contains(MovingSupportSource.nativePedometerGait) &&
        native != null &&
        gps != null &&
        native.movingMs > 0 &&
        gps.movingMs > 0 &&
        native.movingMs <= coverage.nativeStepSupportedMovingMs &&
        native.movingMs + gps.movingMs <= partition.supportedMovingMs &&
        native.distanceMeters > 0 &&
        gps.distanceMeters > 0 &&
        native.distanceMeters.isFinite &&
        gps.distanceMeters.isFinite &&
        native.distanceMeters <=
            stepDistanceMeters + math.max(1e-9, stepDistanceMeters * 1e-12) &&
        gps.distanceMeters <=
            gpsDistanceMeters + math.max(1e-9, gpsDistanceMeters * 1e-12) &&
        native.distanceMeters + gps.distanceMeters <=
            distanceMeters + math.max(1e-9, distanceMeters * 1e-12);
    if (mixedSupported) {
      // One aggregate speed/MET, with every owned metre and millisecond once.
      // The existing aligned-step contract permits corroborated GPS support.
      selected = (
        distanceMeters: native.distanceMeters + gps.distanceMeters,
        movingMs: native.movingMs + gps.movingMs,
      );
      if (same(selected.distanceMeters, distanceMeters) &&
          selected.movingMs == partition.supportedMovingMs) {
        alignment = DistanceTimeAlignment.alignedSupportedStepIntervals;
      } else {
        selectedGps = gps;
        selectedNative = native;
        subset = true;
      }
    } else if (stepDistanceMeters == 0 &&
        sources.length == 1 &&
        sources.contains(MovingSupportSource.gpsAcceptedEdgeTicks) &&
        coverage.matchesGpsDistanceKm(distanceMeters / 1000)) {
      selected = (
        distanceMeters: distanceMeters,
        movingMs: partition.supportedMovingMs,
      );
      alignment = DistanceTimeAlignment.alignedGpsEdges;
    } else if (hasDistanceLedger &&
        activityType.toLowerCase() != 'cycling' &&
        exclusiveSources &&
        stepDistanceMeters > 0 &&
        sources.contains(MovingSupportSource.nativePedometerGait)) {
      final native = coverage.nativeStepEnergySupport;
      if (native != null &&
          native.distanceMeters.isFinite &&
          native.distanceMeters > 0 &&
          native.distanceMeters <=
              stepDistanceMeters + math.max(1e-9, stepDistanceMeters * 1e-12) &&
          native.movingMs > 0 &&
          native.movingMs <= coverage.nativeStepSupportedMovingMs &&
          native.movingMs <= partition.supportedMovingMs) {
        selected = native;
        selectedNative = native;
        if (same(native.distanceMeters, distanceMeters) &&
            same(stepDistanceMeters, distanceMeters) &&
            native.movingMs == partition.supportedMovingMs) {
          alignment = DistanceTimeAlignment.alignedSupportedStepIntervals;
        } else {
          subset = true;
        }
      }
    } else if (stepDistanceMeters == 0 &&
        gpsDistanceMeters > 0 &&
        sources.length == 1 &&
        sources.contains(MovingSupportSource.gpsAcceptedEdgeTicks)) {
      final captureCandidate =
          hasDistanceLedger && weightProvenance == WeightProvenance.userProfile
          ? coverage.captureGpsEnergySupport
          : null;
      final partial = coverage.partialGpsEnergySupport;
      bool admissible(({double distanceMeters, int movingMs})? candidate) =>
          candidate != null &&
          candidate.distanceMeters.isFinite &&
          candidate.distanceMeters > 0 &&
          candidate.distanceMeters <=
              distanceMeters + math.max(1e-9, distanceMeters * 1e-12) &&
          candidate.distanceMeters <=
              gpsDistanceMeters + math.max(1e-9, gpsDistanceMeters * 1e-12) &&
          candidate.movingMs > 0 &&
          candidate.movingMs <= partition.supportedMovingMs;
      final captureValid =
          captureCandidate != null &&
          captureCandidate.captureDurationUs >= 1000 &&
          captureCandidate.captureDurationUs <= kMeasurementMaxSafeInteger &&
          captureCandidate.selectedEdgeCount > 0 &&
          captureCandidate.selectedEdgeCount <= kMeasurementMaxSafeInteger &&
          captureCandidate.captureDurationUs ~/ 1000 ==
              captureCandidate.movingMs &&
          captureCandidate.captureDurationUs <=
              partition.supportedMovingMs * 1000 &&
          captureCandidate.distanceMeters.isFinite &&
          distanceMeters.isFinite &&
          captureCandidate.distanceMeters <=
              distanceMeters +
                  5e-14 *
                      math.max(captureCandidate.distanceMeters, distanceMeters);
      final captureSupport = captureValid
          ? (
              distanceMeters: captureCandidate.distanceMeters,
              movingMs: captureCandidate.movingMs,
            )
          : null;
      // Alternative evidence for the same edges: choose coverage, never sum.
      final useCapture =
          admissible(captureSupport) &&
          (!admissible(partial) ||
              captureSupport!.movingMs > partial!.movingMs);
      final candidate = useCapture ? captureSupport : partial;
      if (admissible(candidate)) {
        selected = candidate;
        selectedGps = candidate;
        subset = true;
        if (useCapture) capture = captureCandidate;
      }
    }
  } // A missing native distance witness does not erase disjoint GPS evidence.
  final gpsOnly = coverage.partialGpsEnergySupport;
  if (selected == null &&
      safeClock &&
      hasDistanceLedger &&
      exclusiveSources &&
      activityType.toLowerCase() != 'cycling' &&
      sources.length == 2 &&
      sources.contains(MovingSupportSource.nativePedometerGait) &&
      sources.contains(MovingSupportSource.gpsAcceptedEdgeTicks) &&
      gpsOnly != null &&
      gpsOnly.distanceMeters.isFinite &&
      gpsOnly.distanceMeters > 0 &&
      gpsOnly.distanceMeters <=
          gpsDistanceMeters + math.max(1e-9, gpsDistanceMeters * 1e-12) &&
      gpsOnly.distanceMeters <=
          distanceMeters + math.max(1e-9, distanceMeters * 1e-12) &&
      gpsOnly.movingMs > 0 &&
      gpsOnly.movingMs <= partition.supportedMovingMs) {
    selected = gpsOnly;
    selectedGps = gpsOnly;
    subset = true;
  }

  final calculation = profile == null
      ? const CalorieComputationResult(
          kcal: 0,
          unroundedKcal: 0,
          metCode: null,
          metValue: null,
          speedKmh: 0,
        )
      : WorkoutMetricsCalculator.computeCaloriesWithProvenance(
          profile: profile,
          activityType: activityType,
          distanceMeters: compendium
              ? (validWeight ? selected?.distanceMeters ?? 0 : 0)
              : distanceMeters,
          durationSec: durationSec,
          movingDurationSec: movingDurationSec,
          elapsedActiveMs: partition.elapsedActiveMs,
          supportedMovingMs: compendium && validWeight
              ? selected?.movingMs
              : null,
        );
  final zero =
      safeClock &&
      distanceMeters == 0 &&
      partition.movingAvailability == MovingAvailability.confirmedZero;
  final available =
      !compendium ||
      (validWeight &&
          (zero ||
              (selected != null &&
                  calculation.metCode != null &&
                  calculation.metValue != null)));
  return RecordEnergyResolution(
    calculation: calculation,
    alignment: alignment,
    available: available,
    partial:
        available &&
        (subset || partition.movingAvailability == MovingAvailability.partial),
    selectedGps: available ? selectedGps : null,
    selectedNative: available ? selectedNative : null,
    capture: available ? capture : null,
  );
}

bool _exclusiveGpsAndNative(MotionCoverageSnapshot coverage) {
  final gpsSpans =
      coverage.gpsEnergyIntervalsUs ??
      coverage.movingIntervalsBySource[MovingSupportSource
          .gpsAcceptedEdgeTicks] ??
      const <MicrosecondInterval>[];
  final nativeSpans =
      coverage.nativeEnergyIntervalsUs ??
      coverage.movingIntervalsBySource[MovingSupportSource
          .nativePedometerGait] ??
      const <MicrosecondInterval>[];
  final gps = [...gpsSpans]..sort((a, b) => a.startUs.compareTo(b.startUs));
  final native = [...nativeSpans]
    ..sort((a, b) => a.startUs.compareTo(b.startUs));
  // Distance custody, not concurrent corroborating gait observations.
  var g = 0, n = 0;
  while (g < gps.length && n < native.length) {
    if (gps[g].endUs <= native[n].startUs) {
      g++;
    } else if (native[n].endUs <= gps[g].startUs) {
      n++;
    } else {
      return false;
    }
  }
  return true;
}
