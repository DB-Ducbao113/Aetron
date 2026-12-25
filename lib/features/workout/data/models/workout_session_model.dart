import 'dart:convert';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

part 'workout_session_model.freezed.dart';
part 'workout_session_model.g.dart';

@freezed
class WorkoutSessionModel with _$WorkoutSessionModel {
  const WorkoutSessionModel._();

  const factory WorkoutSessionModel({
    required String id,
    @JsonKey(name: 'user_id') required String userId,
    @JsonKey(name: 'activity_type') required String activityType,
    @JsonKey(name: 'started_at') required DateTime startedAt,
    @JsonKey(name: 'ended_at') required DateTime endedAt,
    @JsonKey(name: 'duration_sec') required int durationSec,
    @JsonKey(name: 'moving_time_sec') @Default(0) int movingTimeSec,
    @JsonKey(name: 'distance_km') required double distanceKm,
    required int steps,
    @JsonKey(name: 'avg_speed_kmh') required double avgSpeedKmh,
    @JsonKey(name: 'calories_kcal') required double caloriesKcal,
    required String mode,
    @JsonKey(name: 'created_at') required DateTime createdAt,
    @JsonKey(
      name: 'lap_splits',
      fromJson: _lapSplitsFromJson,
      toJson: _lapSplitsToJson,
    )
    @Default(<WorkoutLapSplit>[])
    List<WorkoutLapSplit> lapSplits,
    @JsonKey(
      name: 'gps_analysis',
      fromJson: _gpsAnalysisFromJson,
      toJson: _gpsAnalysisToJson,
    )
    @Default(WorkoutGpsAnalysis())
    WorkoutGpsAnalysis gpsAnalysis,
    @JsonKey(name: 'filtered_route_json', fromJson: _jsonFieldToString)
    @Default('[]')
    String filteredRouteJson,
    @JsonKey(name: 'matched_route_json', fromJson: _jsonFieldToString)
    @Default('[]')
    String matchedRouteJson,
    @JsonKey(name: 'route_match_status')
    @Default('pending')
    String routeMatchStatus,
    @JsonKey(name: 'route_match_confidence') double? routeMatchConfidence,
    @JsonKey(name: 'route_distance_source')
    @Default('filtered')
    String routeDistanceSource,
    @JsonKey(name: 'matched_distance_km') double? matchedDistanceKm,
    @JsonKey(
      name: 'route_match_metrics_json',
      fromJson: _jsonMetricsFieldToString,
    )
    @Default('{}')
    String routeMatchMetricsJson,
  }) = _WorkoutSessionModel;

  factory WorkoutSessionModel.fromJson(Map<String, dynamic> json) =>
      _$WorkoutSessionModelFromJson(json);

  factory WorkoutSessionModel.fromEntity(WorkoutSession entity) {
    return WorkoutSessionModel(
      id: entity.id,
      userId: entity.userId,
      activityType: entity.activityType,
      startedAt: entity.startedAt,
      endedAt: entity.endedAt,
      durationSec: entity.durationSec,
      movingTimeSec: entity.movingTimeSec,
      distanceKm: entity.distanceKm,
      steps: entity.steps,
      avgSpeedKmh: entity.avgSpeedKmh,
      caloriesKcal: entity.caloriesKcal,
      mode: entity.mode,
      createdAt: entity.createdAt,
      lapSplits: entity.lapSplits,
      gpsAnalysis: entity.gpsAnalysis,
      filteredRouteJson: entity.filteredRouteJson,
      matchedRouteJson: entity.matchedRouteJson,
      routeMatchStatus: entity.routeMatchStatus,
      routeMatchConfidence: entity.routeMatchConfidence,
      routeDistanceSource: entity.routeDistanceSource,
      matchedDistanceKm: entity.matchedDistanceKm,
      routeMatchMetricsJson: entity.routeMatchMetricsJson,
    );
  }

  WorkoutSession toEntity() {
    return WorkoutSession(
      id: id,
      userId: userId,
      activityType: activityType,
      startedAt: startedAt,
      endedAt: endedAt,
      durationSec: durationSec,
      movingTimeSec: movingTimeSec,
      distanceKm: distanceKm,
      steps: steps,
      avgSpeedKmh: avgSpeedKmh,
      caloriesKcal: caloriesKcal,
      mode: mode,
      createdAt: createdAt,
      lapSplits: lapSplits,
      gpsAnalysis: gpsAnalysis,
      filteredRouteJson: filteredRouteJson,
      matchedRouteJson: matchedRouteJson,
      routeMatchStatus: routeMatchStatus,
      routeMatchConfidence: routeMatchConfidence,
      routeDistanceSource: routeDistanceSource,
      matchedDistanceKm: matchedDistanceKm,
      routeMatchMetricsJson: routeMatchMetricsJson,
    );
  }
}

String _jsonFieldToString(dynamic json) {
  if (json == null) return '[]';
  if (json is String) return json;
  try {
    return jsonEncode(json);
  } catch (_) {
    return '[]';
  }
}

String _jsonMetricsFieldToString(dynamic json) {
  if (json == null) return '{}';
  if (json is String) return json;
  try {
    return jsonEncode(json);
  } catch (_) {
    return '{}';
  }
}

List<WorkoutLapSplit> _lapSplitsFromJson(dynamic json) {
  if (json == null) return const <WorkoutLapSplit>[];
  dynamic data = json;
  if (data is String) {
    try {
      data = jsonDecode(data);
    } catch (_) {
      return const <WorkoutLapSplit>[];
    }
  }
  if (data is! List) return const <WorkoutLapSplit>[];
  return data
      .whereType<Map>()
      .map((item) => WorkoutLapSplit.fromJson(Map<String, dynamic>.from(item)))
      .toList();
}

List<Map<String, dynamic>> _lapSplitsToJson(List<WorkoutLapSplit> splits) {
  return splits.map((split) => split.toJson()).toList();
}

WorkoutGpsAnalysis _gpsAnalysisFromJson(dynamic json) {
  if (json == null) return const WorkoutGpsAnalysis();
  dynamic data = json;
  if (data is String) {
    try {
      data = jsonDecode(data);
    } catch (_) {
      return const WorkoutGpsAnalysis();
    }
  }
  if (data is! Map) return const WorkoutGpsAnalysis();
  return WorkoutGpsAnalysis.fromJson(Map<String, dynamic>.from(data));
}

Map<String, dynamic> _gpsAnalysisToJson(WorkoutGpsAnalysis analysis) {
  return analysis.toJson();
}
