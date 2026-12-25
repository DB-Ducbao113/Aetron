import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/gps_gap_segment.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:latlong2/latlong.dart';

export 'package:fitness_exercise_application/features/workout/domain/models/gps_gap_segment.dart';

enum RecordingState {
  idle,
  initializing,
  active,
  paused,
  stopping,
  finished,
  error,
}

class WorkoutSessionState {
  final RecordingState status;
  final String? sessionId;
  final String activityType;

  final String trackingMode;
  // Preserve the classifier input so travel never corroborates itself.
  final String sensorEnvironmentHint;
  final bool gpsTravelConfirmed;
  String get environmentHint => gpsTravelConfirmed && recordingSource == 'gps'
      ? 'outdoor'
      : sensorEnvironmentHint;

  final String recordingSource;
  final bool gpsFallbackActive;
  final bool modeDecisionLocked;

  final int durationSeconds;
  final int? elapsedActiveMs;
  final int movingTimeSeconds;
  final double distanceMeters;
  final double speedKmh;
  final double avgSpeedKmh;
  final int stepCount;
  final int currentCadenceSpm;
  final int avgCadenceSpm;
  final double strideLengthMeters;
  final int adaptiveStepCount;
  final double stepDistanceMeters;
  final double gpsDistanceMeters;
  final int researchDetectedSteps;
  final int forestOakDetectedSteps;
  final int xuDetectedSteps;
  final int caloriesBurned;
  final bool? liveCaloriesAvailable;
  final bool liveCaloriesLessThanOne;
  final String? finalRouteMatchMetricsJson;
  final List<LatLng> filteredRoutePoints;
  final List<LatLng> smoothedRoutePoints;
  final List<LatLng> routePoints;
  final List<List<LatLng>> routeSegments;
  final List<List<LatLng>> smoothedRouteSegments;
  final List<GpsValidationDebugEntry> gpsDebugEntries;
  final List<WorkoutLapSplit> lapSplits;
  final WorkoutGpsAnalysis gpsAnalysis;

  final LatLng? initialPosition;
  final LatLng? currentLatLng;
  final LatLng? smoothedCurrentLatLng;
  final bool isIndoorSyntheticRoute;
  final double indoorSyntheticHeadingDeg;
  final LatLng? gpsGapMarker;
  final List<GpsGapSegment> gpsGapSegments;
  final bool followUser;
  final bool isGpsSignalWeak;
  final bool isStationaryByGps;
  final GpsConfidence gpsConfidence;
  final double lastGpsGapDurationSec;
  final int pausedAutoStopRemainingSeconds;
  final int recenterRequestId;
  final String? errorMessage;
  final DateTime? startedAt;

  double get paceMinPerKm {
    if (avgSpeedKmh < 0.3) return 0;
    return 60.0 / avgSpeedKmh;
  }

  WorkoutSessionState({
    required this.status,
    this.sessionId,
    required this.activityType,
    required this.trackingMode,
    String environmentHint = 'detecting',
    this.gpsTravelConfirmed = false,
    this.recordingSource = 'gps',
    this.gpsFallbackActive = false,
    this.modeDecisionLocked = false,
    this.durationSeconds = 0,
    this.elapsedActiveMs,
    this.movingTimeSeconds = 0,
    this.distanceMeters = 0,
    this.speedKmh = 0,
    this.avgSpeedKmh = 0,
    this.stepCount = 0,
    this.currentCadenceSpm = 0,
    this.avgCadenceSpm = 0,
    this.strideLengthMeters = 0.75,
    this.adaptiveStepCount = 0,
    this.stepDistanceMeters = 0,
    this.gpsDistanceMeters = 0,
    this.researchDetectedSteps = 0,
    this.forestOakDetectedSteps = 0,
    this.xuDetectedSteps = 0,
    this.caloriesBurned = 0,
    this.liveCaloriesAvailable,
    this.liveCaloriesLessThanOne = false,
    this.finalRouteMatchMetricsJson,
    this.filteredRoutePoints = const [],
    this.smoothedRoutePoints = const [],
    this.routePoints = const [],
    this.routeSegments = const [],
    this.smoothedRouteSegments = const [],
    this.gpsDebugEntries = const [],
    this.lapSplits = const [],
    this.gpsAnalysis = const WorkoutGpsAnalysis(),
    this.initialPosition,
    this.currentLatLng,
    this.smoothedCurrentLatLng,
    this.isIndoorSyntheticRoute = false,
    this.indoorSyntheticHeadingDeg = 0,
    this.gpsGapMarker,
    this.gpsGapSegments = const [],
    this.followUser = true,
    this.isGpsSignalWeak = false,
    this.isStationaryByGps = false,
    this.gpsConfidence = GpsConfidence.high,
    this.lastGpsGapDurationSec = 0,
    this.pausedAutoStopRemainingSeconds = 0,
    this.recenterRequestId = 0,
    this.errorMessage,
    this.startedAt,
  }) : sensorEnvironmentHint = environmentHint;

  WorkoutSessionState copyWith({
    RecordingState? status,
    String? sessionId,
    String? activityType,
    String? trackingMode,
    String? environmentHint,
    bool? gpsTravelConfirmed,
    String? recordingSource,
    bool? gpsFallbackActive,
    bool? modeDecisionLocked,
    int? durationSeconds,
    int? elapsedActiveMs,
    int? movingTimeSeconds,
    double? distanceMeters,
    double? speedKmh,
    double? avgSpeedKmh,
    int? stepCount,
    int? currentCadenceSpm,
    int? avgCadenceSpm,
    double? strideLengthMeters,
    int? adaptiveStepCount,
    double? stepDistanceMeters,
    double? gpsDistanceMeters,
    int? researchDetectedSteps,
    int? forestOakDetectedSteps,
    int? xuDetectedSteps,
    int? caloriesBurned,
    bool? liveCaloriesAvailable,
    bool? liveCaloriesLessThanOne,
    String? finalRouteMatchMetricsJson,
    List<LatLng>? filteredRoutePoints,
    List<LatLng>? smoothedRoutePoints,
    List<LatLng>? routePoints,
    List<List<LatLng>>? routeSegments,
    List<List<LatLng>>? smoothedRouteSegments,
    List<GpsValidationDebugEntry>? gpsDebugEntries,
    List<WorkoutLapSplit>? lapSplits,
    WorkoutGpsAnalysis? gpsAnalysis,
    LatLng? initialPosition,
    LatLng? currentLatLng,
    LatLng? smoothedCurrentLatLng,
    bool? isIndoorSyntheticRoute,
    double? indoorSyntheticHeadingDeg,
    LatLng? gpsGapMarker,
    List<GpsGapSegment>? gpsGapSegments,
    bool? followUser,
    bool? isGpsSignalWeak,
    bool? isStationaryByGps,
    GpsConfidence? gpsConfidence,
    double? lastGpsGapDurationSec,
    int? pausedAutoStopRemainingSeconds,
    int? recenterRequestId,
    String? errorMessage,
    DateTime? startedAt,
  }) {
    return WorkoutSessionState(
      status: status ?? this.status,
      sessionId: sessionId ?? this.sessionId,
      activityType: activityType ?? this.activityType,
      trackingMode: trackingMode ?? this.trackingMode,
      environmentHint: environmentHint ?? sensorEnvironmentHint,
      gpsTravelConfirmed:
          (status ?? this.status) == RecordingState.active &&
          (gpsTravelConfirmed ?? this.gpsTravelConfirmed),
      recordingSource: recordingSource ?? this.recordingSource,
      gpsFallbackActive: gpsFallbackActive ?? this.gpsFallbackActive,
      modeDecisionLocked: modeDecisionLocked ?? this.modeDecisionLocked,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      elapsedActiveMs: elapsedActiveMs ?? this.elapsedActiveMs,
      movingTimeSeconds: movingTimeSeconds ?? this.movingTimeSeconds,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      speedKmh: speedKmh ?? this.speedKmh,
      avgSpeedKmh: avgSpeedKmh ?? this.avgSpeedKmh,
      stepCount: stepCount ?? this.stepCount,
      currentCadenceSpm: currentCadenceSpm ?? this.currentCadenceSpm,
      avgCadenceSpm: avgCadenceSpm ?? this.avgCadenceSpm,
      strideLengthMeters: strideLengthMeters ?? this.strideLengthMeters,
      adaptiveStepCount: adaptiveStepCount ?? this.adaptiveStepCount,
      stepDistanceMeters: stepDistanceMeters ?? this.stepDistanceMeters,
      gpsDistanceMeters: gpsDistanceMeters ?? this.gpsDistanceMeters,
      researchDetectedSteps:
          researchDetectedSteps ?? this.researchDetectedSteps,
      forestOakDetectedSteps:
          forestOakDetectedSteps ?? this.forestOakDetectedSteps,
      xuDetectedSteps: xuDetectedSteps ?? this.xuDetectedSteps,
      caloriesBurned: caloriesBurned ?? this.caloriesBurned,
      liveCaloriesAvailable:
          liveCaloriesAvailable ?? this.liveCaloriesAvailable,
      liveCaloriesLessThanOne:
          liveCaloriesLessThanOne ?? this.liveCaloriesLessThanOne,
      finalRouteMatchMetricsJson:
          finalRouteMatchMetricsJson ?? this.finalRouteMatchMetricsJson,
      filteredRoutePoints: filteredRoutePoints ?? this.filteredRoutePoints,
      smoothedRoutePoints: smoothedRoutePoints ?? this.smoothedRoutePoints,
      routePoints: routePoints ?? this.routePoints,
      routeSegments: routeSegments ?? this.routeSegments,
      smoothedRouteSegments:
          smoothedRouteSegments ?? this.smoothedRouteSegments,
      gpsDebugEntries: gpsDebugEntries ?? this.gpsDebugEntries,
      lapSplits: lapSplits ?? this.lapSplits,
      gpsAnalysis: gpsAnalysis ?? this.gpsAnalysis,
      initialPosition: initialPosition ?? this.initialPosition,
      currentLatLng: currentLatLng ?? this.currentLatLng,
      smoothedCurrentLatLng:
          smoothedCurrentLatLng ?? this.smoothedCurrentLatLng,
      isIndoorSyntheticRoute:
          isIndoorSyntheticRoute ?? this.isIndoorSyntheticRoute,
      indoorSyntheticHeadingDeg:
          indoorSyntheticHeadingDeg ?? this.indoorSyntheticHeadingDeg,
      gpsGapMarker: gpsGapMarker ?? this.gpsGapMarker,
      gpsGapSegments: gpsGapSegments ?? this.gpsGapSegments,
      followUser: followUser ?? this.followUser,
      isGpsSignalWeak: isGpsSignalWeak ?? this.isGpsSignalWeak,
      isStationaryByGps: isStationaryByGps ?? this.isStationaryByGps,
      gpsConfidence: gpsConfidence ?? this.gpsConfidence,
      lastGpsGapDurationSec:
          lastGpsGapDurationSec ?? this.lastGpsGapDurationSec,
      pausedAutoStopRemainingSeconds:
          pausedAutoStopRemainingSeconds ?? this.pausedAutoStopRemainingSeconds,
      recenterRequestId: recenterRequestId ?? this.recenterRequestId,
      errorMessage: errorMessage,
      startedAt: startedAt ?? this.startedAt,
    );
  }
}
