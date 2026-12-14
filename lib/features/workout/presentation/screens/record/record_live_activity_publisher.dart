import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordLiveActivityPublisher {
  RecordLiveActivityPublisher(this._ref);

  final Ref _ref;
  static RecordLiveActivityPublisher? _owner;
  IosLiveActivityService? _service;
  bool _useMetricUnits = true;
  String _languageCode = 'vi';
  bool _lastPartial = false;
  bool _lastLessThanOne = false;

  void sync(
    WorkoutSessionState state, {
    bool caloriesPartial = false,
    bool caloriesLessThanOne = false,
  }) {
    _owner = this;
    _lastPartial = caloriesPartial;
    _lastLessThanOne = caloriesLessThanOne;
    final liveActivity = _ref.read(iosLiveActivityServiceProvider);
    if (!liveActivity.isSupportedPlatform) return;
    final useMetricUnits =
        _ref.read(metricUnitsPreferenceProvider).value ?? true;
    final lang = _ref.read(appLanguageProvider);
    _service = liveActivity;
    _useMetricUnits = useMetricUnits;
    _languageCode = lang.name;
    final effectiveStatus = state.isAutoPaused ? 'paused' : state.status.name;
    unawaited(
      liveActivity.syncWorkout(
        activityType: state.activityType,
        trackingMode: state.trackingMode,
        status: effectiveStatus,
        durationSeconds: state.durationSeconds,
        distanceMeters: state.distanceMeters,
        avgSpeedKmh: state.avgSpeedKmh,
        caloriesBurned: state.caloriesBurned,
        caloriesAvailable: state.liveCaloriesAvailable == true,
        caloriesPartial: caloriesPartial,
        caloriesLessThanOne: caloriesLessThanOne,
        useMetricUnits: useMetricUnits,
        languageCode: lang.name,
      ),
    );
  }

  Future<void> end(WorkoutSessionState state) {
    if (!identical(_owner, this)) return Future<void>.value();
    _owner = null;
    final coverage = ScientificResultMetadata.resolveCoverage(
      state.finalRouteMatchMetricsJson,
      storedDurationSec: state.durationSeconds,
      storedMovingTimeSec: state.movingTimeSeconds,
      activityType: state.activityType,
      canonicalDistanceKm: state.distanceMeters / 1000,
    ).coverage;
    final liveActivity = _service;
    if (liveActivity == null || !liveActivity.isSupportedPlatform) {
      return Future<void>.value();
    }
    return liveActivity.endWorkout(
      activityType: state.activityType,
      trackingMode: state.trackingMode,
      durationSeconds: state.durationSeconds,
      distanceMeters: state.distanceMeters,
      avgSpeedKmh: state.avgSpeedKmh,
      caloriesBurned: state.caloriesBurned,
      caloriesAvailable: state.liveCaloriesAvailable == true,
      caloriesPartial: coverage == null
          ? _lastPartial
          : coverage.metricAvailability.calories ==
                MetricAvailabilityStatus.partialEstimate,
      caloriesLessThanOne: coverage == null
          ? _lastLessThanOne
          : state.liveCaloriesAvailable == true &&
                state.caloriesBurned == 0 &&
                (coverage.metValueUsed ?? 0) > 0,
      useMetricUnits: _useMetricUnits,
      languageCode: _languageCode,
    );
  }
}
