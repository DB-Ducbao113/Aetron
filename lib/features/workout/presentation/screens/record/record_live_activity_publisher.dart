import 'dart:async';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecordLiveActivityPublisher {
  const RecordLiveActivityPublisher(this._ref);

  final Ref _ref;

  void sync(WorkoutSessionState state) {
    final liveActivity = _ref.read(iosLiveActivityServiceProvider);
    if (!liveActivity.isSupportedPlatform) return;
    final useMetricUnits =
        _ref.read(metricUnitsPreferenceProvider).value ?? true;
    final lang = _ref.read(appLanguageProvider);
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
        useMetricUnits: useMetricUnits,
        languageCode: lang.name,
      ),
    );
  }

  Future<void> end(WorkoutSessionState state) {
    final liveActivity = _ref.read(iosLiveActivityServiceProvider);
    if (!liveActivity.isSupportedPlatform) return Future<void>.value();
    final useMetricUnits =
        _ref.read(metricUnitsPreferenceProvider).value ?? true;
    final lang = _ref.read(appLanguageProvider);
    return liveActivity.endWorkout(
      activityType: state.activityType,
      trackingMode: state.trackingMode,
      durationSeconds: state.durationSeconds,
      distanceMeters: state.distanceMeters,
      avgSpeedKmh: state.avgSpeedKmh,
      caloriesBurned: state.caloriesBurned,
      useMetricUnits: useMetricUnits,
      languageCode: lang.name,
    );
  }
}
