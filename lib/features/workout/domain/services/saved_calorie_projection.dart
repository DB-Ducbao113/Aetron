import 'dart:convert';
import '../entities/workout_session.dart';
import '../models/measurement_coverage_contract.dart';
import 'scientific_result_metadata.dart';
import 'capture_calorie_evidence.dart';

enum SavedCalorieDisplayState {
  availablePositive,
  availableTrueZero,
  partialPositive,
  partialSubOne,
  measuredSubOne,
  unavailable,
}

class LocalCalorieProofResult {
  const LocalCalorieProofResult({
    required this.kcal,
    required this.unroundedKcal,
    required this.sourceMetres,
    required this.sourceMovingMs,
    this.weightKg,
    this.sources = const [],
    this.reason = '',
  });
  final double kcal, unroundedKcal, sourceMetres;
  final int sourceMovingMs;
  final double? weightKg;
  final List<({MovingSupportSource source, double metres, int movingMs})>
  sources;
  final String reason;
  bool get lessThanOne => unroundedKcal > 0 && unroundedKcal < 1;
  bool get isPartial => true;
  List<MovingSupportSource> get supportedSources =>
      sources.map((e) => e.source).toList();
}

class SavedCalorieDisplay {
  const SavedCalorieDisplay({
    required this.roundedKcal,
    required this.isPartial,
    required this.lessThanOne,
    required this.available,
    required this.state,
  });
  const SavedCalorieDisplay.unavailable()
    : roundedKcal = null,
      isPartial = false,
      lessThanOne = false,
      available = false,
      state = SavedCalorieDisplayState.unavailable;
  final int? roundedKcal;
  final bool isPartial, lessThanOne, available;
  final SavedCalorieDisplayState state;
  String semantics({required bool isVi}) {
    final prefix = isVi ? 'Calo: ' : 'Calories: ';
    if (!available) return '$prefix${isVi ? 'chưa có dữ liệu' : 'unavailable'}';
    final quantity = lessThanOne
        ? (isVi ? 'dưới 1 kilocalo' : 'less than 1 kilocalorie')
        : isPartial
        ? (isVi
              ? 'khoảng $roundedKcal kilocalo'
              : 'about $roundedKcal kilocalories')
        : (isVi ? '$roundedKcal kilocalo' : '$roundedKcal kilocalories');
    return '$prefix$quantity${isPartial ? (isVi ? ', ước tính một phần' : ', partial estimate') : ''}';
  }

  String? subtitle({required bool isVi}) {
    if (!available) return isVi ? 'Chưa có dữ liệu' : 'Unavailable';
    if (lessThanOne && isPartial) {
      return isVi
          ? 'Ước tính một phần, dưới 1 kcal'
          : 'Partial estimate, less than 1 kcal';
    }
    if (lessThanOne) return isVi ? 'Dưới 1 kcal' : 'Less than 1 kcal';
    if (isPartial) return isVi ? 'Ước tính một phần' : 'Partial estimate';
    return null;
  }

  String format({String unit = 'kcal'}) => !available
      ? '--'
      : lessThanOne
      ? '<1 $unit'
      : '${isPartial ? '~' : ''}$roundedKcal $unit';
}

abstract final class SavedCalorieProjection {
  static SavedCalorieDisplay resolve(
    WorkoutSession workout, {
    LocalCalorieProofResult? proof,
  }) {
    try {
      final raw = workout.routeMatchMetricsJson;
      if (raw.trim().isNotEmpty && jsonDecode(raw) is! Map) {
        return const SavedCalorieDisplay.unavailable();
      }
      final coverage = workout.measurementCoverage;
      if (coverage.isMalformed) return const SavedCalorieDisplay.unavailable();
      final value = workout.displayCaloriesKcal;
      if (value != null) {
        final partial =
            coverage.coverage?.metricAvailability.calories ==
            MetricAvailabilityStatus.partialEstimate;
        final sub =
            (value > 0 && value < 1) ||
            (value == 0 && partial && _supportedRoundedSubOne(workout));
        return SavedCalorieDisplay(
          roundedKcal: value.round(),
          isPartial: partial,
          lessThanOne: sub,
          available: true,
          state: sub
              ? (partial
                    ? SavedCalorieDisplayState.partialSubOne
                    : SavedCalorieDisplayState.measuredSubOne)
              : partial && value > 0
              ? SavedCalorieDisplayState.partialPositive
              : value == 0
              ? SavedCalorieDisplayState.availableTrueZero
              : SavedCalorieDisplayState.availablePositive,
        );
      }
      if (proof == null) return const SavedCalorieDisplay.unavailable();
      return SavedCalorieDisplay(
        roundedKcal: proof.kcal.round(),
        isPartial: true,
        lessThanOne: proof.lessThanOne,
        available: true,
        state: proof.lessThanOne
            ? SavedCalorieDisplayState.partialSubOne
            : SavedCalorieDisplayState.partialPositive,
      );
    } catch (_) {
      return const SavedCalorieDisplay.unavailable();
    }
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
bool isSavedCalorieSnapshotSafe(Map snapshot) {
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

// Old saved rows can hold a rounded zero while retaining the admitted capture
// and the exact provenance used by the existing compendium calculation.
bool _supportedRoundedSubOne(WorkoutSession workout) {
  final coverage = workout.measurementCoverage.coverage;
  if (coverage == null ||
      coverage.energyBasis != EnergyBasis.grossCompendium2024_1kcalPerKgH) {
    return false;
  }
  final data = ScientificResultMetadata.decode(workout.routeMatchMetricsJson);
  final summary = data['client_research_summary'];
  final audit = summary is Map && summary['audit'] is Map
      ? summary['audit'] as Map
      : data;
  if (audit['calorie_scope'] != 'accepted_capture_edges_under_tick_budget_v1' ||
      !captureCalorieEvidenceValid(audit, coverage, workout.distanceKm)) {
    return false;
  }
  final moving = audit['calorie_supported_gps_moving_ms'];
  final metres = audit['calorie_supported_gps_distance_m'];
  final weight = coverage.weightKgUsed;
  final met = coverage.metValueUsed;
  if (moving is! num ||
      moving <= 0 ||
      metres is! num ||
      metres <= 0 ||
      weight == null ||
      weight <= 0 ||
      met == null ||
      met <= 0) {
    return false;
  }
  final energy = met * weight * moving / Duration.millisecondsPerHour;
  return energy.isFinite && energy > 0 && energy < 0.5;
}
