import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/route_match_result.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/route_match_quality_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final started = DateTime.utc(2026, 11, 18);
  const route = [
    [LatLng(10, 106), LatLng(10.0001, 106)],
    [LatLng(10.01, 106), LatLng(10.0101, 106)],
  ];

  test('GPS workouts save and upload the displayed distance and calories', () {
    final session = const WorkoutSessionFinalizer()
        .finalize(
          state: WorkoutSessionState(
            status: RecordingState.stopping,
            activityType: 'Walking',
            trackingMode: 'outdoor',
            startedAt: started,
            durationSeconds: 60,
            movingTimeSeconds: 60,
            distanceMeters: 42.5,
            gpsDistanceMeters: 42.5,
            caloriesBurned: 7,
          ),
          userId: 'user-test',
          finishedAt: started.add(const Duration(seconds: 60)),
          caloriesBurned: 11,
          fallbackStrideLengthMeters: .75,
          trackingEngine: const WorkoutTrackingEngine(),
          rawGpsPositions: [
            for (var i = 0; i < 2; i++)
              Position(
                latitude: 10 + i * .0001,
                longitude: 106,
                timestamp: started.add(Duration(seconds: i * 10)),
                accuracy: 6,
                altitude: 0,
                altitudeAccuracy: 0,
                heading: 0,
                headingAccuracy: 0,
                speed: 1,
                speedAccuracy: 0,
              ),
          ],
          filteredRouteSegments: route,
        )
        .session;
    final archive = WorkoutRemoteDataSource.buildResearchResult(session)!;
    expect(session.distanceKm, .0425);
    expect(session.caloriesKcal, 7);
    expect(archive['distance_km'], .0425);
    expect(archive['calories_kcal'], 7);
    expect(archive['audit']['distance_selection_policy'], 'recorded_gps_distance');

    const rawAudit = WorkoutGpsAnalysis(validDistanceKm: .09);
    expect(session.copyWith(gpsAnalysis: rawAudit).displayDistanceKm, .0425);
    final row = WorkoutSessionModel.fromEntity(session).toJson()
      ..['client_research_result_json'] = archive
      ..['processing_status'] = 'client_finalized'
      ..['gps_analysis'] = rawAudit.toJson()
      ..['route_match_metrics_json'] = {
        'distance_provenance': 'client_recording_unreplayed',
        'client_scientific_reconciliation': {'selected': true},
        'workout_validity_status': 'unverified',
      };
    final cloud = WorkoutRemoteDataSource.decodeRemoteSession(row);
    expect(cloud.displayDistanceKm, .0425);
    expect(cloud.gpsAnalysis.validDistanceKm, .09);
    expect(cloud.gpsAnalysis.validityFlag, WorkoutValidityFlag.unverified);
  });

  test('zero GPS distance keeps zero kcal even if steps were detected', () {
    final finalization = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Walking',
        trackingMode: 'outdoor',
        startedAt: started,
        durationSeconds: 60,
        caloriesBurned: 9,
        stepCount: 99,
      ),
      userId: 'user-test',
      finishedAt: started.add(const Duration(seconds: 60)),
      caloriesBurned: 9,
      fallbackStrideLengthMeters: .75,
      trackingEngine: const WorkoutTrackingEngine(),
      rawGpsPositions: [
        for (var i = 0; i <= 60; i++)
          Position(
            latitude: 10,
            longitude: 106,
            timestamp: started.add(Duration(seconds: i)),
            accuracy: 6,
            altitude: 0,
            altitudeAccuracy: 0,
            heading: 0,
            headingAccuracy: 0,
            speed: 0,
            speedAccuracy: 0,
          ),
      ],
      filteredRouteSegments: const [
        [LatLng(10, 106)],
      ],
      enableTrajectoryPreprocessing: true,
    );

    expect(finalization.session.distanceKm, 0);
    expect(finalization.session.steps, 99);
    expect(finalization.session.caloriesKcal, 0);
  });

  test(
    'a finalized stationary verdict overrides stale confirmed GPS analysis',
    () {
      final row = <String, dynamic>{
        'id': 'stationary-workout',
        'user_id': 'user-test',
        'activity_type': 'walking',
        'started_at': started.toIso8601String(),
        'ended_at': started.add(const Duration(minutes: 1)).toIso8601String(),
        'duration_sec': 60,
        'distance_km': 0.0,
        'steps': 0,
        'avg_speed_kmh': 0.0,
        'calories_kcal': 0.0,
        'mode': 'outdoor',
        'created_at': started.toIso8601String(),
        'processing_status': 'client_finalized',
        'metrics_version': 2,
        'gps_analysis': {'validDistanceKm': 0.09, 'validityFlag': 'verified'},
        'route_match_metrics_json': {
          'workout_validity_status': 'unverified',
          'workout_validity_reason': 'stationary_gps',
        },
      };
      final session = WorkoutRemoteDataSource.decodeRemoteSession(row);
      expect(session.gpsAnalysis.validityFlag.name, 'unverified');
      expect(session.gpsAnalysis.validDistanceKm, 0);
      expect(
        ScientificResultMetadata.hasFinalServerVerdict(
          session.routeMatchMetricsJson,
        ),
        isTrue,
      );

      row['processing_status'] = 'client_processing';
      final pending = WorkoutRemoteDataSource.decodeRemoteSession(row);
      expect(pending.gpsAnalysis.validDistanceKm, 0.09);

      row['processing_status'] = 'client_finalized';
      row['distance_km'] = 0.09;
      row['route_match_metrics_json']['workout_validity_reason'] =
          'gps_displacement_unconfirmed';
      final unconfirmed = WorkoutRemoteDataSource.decodeRemoteSession(row);
      expect(unconfirmed.gpsAnalysis.validityFlag.name, 'unverified');
      expect(unconfirmed.distanceKm, 0.09);
    },
  );

  test(
    'mixed workout keeps separated step distance, never bridges route gaps',
    () {
      final expectedGps = route.fold<double>(
        0,
        (sum, s) =>
            sum +
            Geolocator.distanceBetween(
              s.first.latitude,
              s.first.longitude,
              s.last.latitude,
              s.last.longitude,
            ),
      );
      for (final finalMode in ['outdoor', 'indoor']) {
        final session = const WorkoutSessionFinalizer()
            .finalize(
              state: WorkoutSessionState(
                status: RecordingState.stopping,
                activityType: 'Walking',
                trackingMode: finalMode,
                startedAt: started,
                durationSeconds: 120,
                movingTimeSeconds: 100,
                distanceMeters: expectedGps + 50,
                gpsDistanceMeters: expectedGps,
                stepDistanceMeters: 50,
                stepCount: 90,
                researchDetectedSteps: 70,
                forestOakDetectedSteps: 20,
                adaptiveStepCount: 40,
              ),
              userId: 'user-test',
              finishedAt: started.add(const Duration(seconds: 120)),
              caloriesBurned: 10,
              fallbackStrideLengthMeters: .75,
              trackingEngine: const WorkoutTrackingEngine(),
              rawGpsPositions: const [],
              filteredRouteSegments: route,
              gpsAlgorithm: 'aekf_4state',
              enableTrajectoryPreprocessing: true,
            )
            .session;
        expect(session.distanceKm, closeTo((expectedGps + 50) / 1000, 1e-9));
        expect(session.matchedRouteJson, '[]');
        expect(session.steps, 90);
        final archive = WorkoutRemoteDataSource.buildResearchResult(session)!;
        expect(archive['version'], 1);
        expect(archive['session_id'], session.id);
        expect(archive['activity_type'], 'walking');
        expect(archive['filtered_route'], hasLength(2));
        expect(archive['audit']['step_distance_m'], 50);
        expect(archive['audit']['oxford_detected_step_count'], 70);
        expect(archive['audit']['forest_oak_detected_step_count'], 20);
        expect(
          archive['audit']['distance_selection_policy'],
          'segmented_gps_plus_step_distance',
        );

        final remote = WorkoutSessionModel.fromEntity(session).toJson()
          ..['client_research_result_json'] = archive
          ..['route_match_metrics_json'] = {
            'client_scientific_reconciliation': {
              'selected': false,
              'exact_replay': false,
            },
            'route_source': 'none',
          }
          ..['processing_status'] = 'client_finalized'
          ..['filtered_route_json'] = []
          ..['matched_route_json'] = []
          ..['route_match_status'] = 'not_requested';
        final decoded = WorkoutRemoteDataSource.decodeRemoteSession(remote);
        final audit = jsonDecode(decoded.routeMatchMetricsJson) as Map;
        expect(
          audit['client_research_summary']['audit']['step_distance_m'],
          50,
        );
        expect(
          audit['client_research_summary'].containsKey('filtered_route'),
          false,
        );
        expect(audit['client_scientific_reconciliation']['selected'], false);
        expect(
          ScientificResultMetadata.hasFinalServerVerdict(
            decoded.routeMatchMetricsJson,
          ),
          true,
        );
        expect(
          WorkoutRemoteDataSource.buildResearchResult(decoded),
          isNull,
          reason: 'Server records must not be uploaded as fresh client claims',
        );
      }
    },
  );

  test(
    'pending remote data does not erase cached scientific audit or claim final verdict',
    () {
      const local =
          '{"scientific_result_version":1,"gps_algorithm":"aekf_4state"}';
      final pending = ScientificResultMetadata.fromRemote({
        'processing_status': 'client_finished_pending_processing',
        'client_research_result_json': {'version': 1},
        'route_match_metrics_json': {'live_snapshot': true},
      });
      expect(ScientificResultMetadata.hasFinalServerVerdict(pending), false);
      final merged = ScientificResultMetadata.mergeCache(
        local,
        '{"legacy":true}',
      );
      expect(
        jsonDecode(merged)['client_research_summary']['audit']['gps_algorithm'],
        'aekf_4state',
      );
      expect(ScientificResultMetadata.mergeCache(merged, '{}'), merged);
    },
  );

  test('raw evidence count follows remote GPS conflict keys', () {
    Position fix(double latitude) => Position(
      latitude: latitude,
      longitude: 106,
      timestamp: started,
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    final first = fix(10);
    final finalization = const WorkoutSessionFinalizer().finalize(
      state: WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Walking',
        trackingMode: 'outdoor',
        startedAt: started,
        durationSeconds: 10,
        movingTimeSeconds: 10,
      ),
      userId: 'user-test',
      finishedAt: started.add(const Duration(seconds: 10)),
      caloriesBurned: 0,
      fallbackStrideLengthMeters: .75,
      trackingEngine: const WorkoutTrackingEngine(),
      rawGpsPositions: [first, first, fix(10.00001)],
      filteredRouteSegments: const [],
      enableTrajectoryPreprocessing: false,
      enableTrajectoryReconstruction: false,
    );
    final archive = WorkoutRemoteDataSource.buildResearchResult(
      finalization.session,
    )!;
    expect(archive['audit']['raw_gps_observation_count'], 3);
    expect(archive['audit']['raw_gps_fix_count'], 2);
  });

  test('reconstruction never becomes map-matched distance', () {
    const service = RouteMatchQualityService();
    for (final status in [
      'reconstructed_pchip',
      'reconstructed_linear',
      'not_requested',
    ]) {
      final result = service.normalize(
        RouteMatchResult(
          sessionId: 'session',
          matchedRouteJson: '[[{"lat":10,"lng":106},{"lat":10.001,"lng":106}]]',
          routeMatchStatus: status,
          routeDistanceSource: 'matched',
          routeMatchConfidence: .99,
          matchedDistanceKm: 2,
          routeMatchMetricsJson: '{}',
        ),
      );
      expect(result.routeDistanceSource, 'filtered');
      expect(result.matchedDistanceKm, isNull);
      expect(result.routeMatchConfidence, isNull);
      expect(result.routeMatchStatus, status);
      if (status == 'not_requested') {
        expect(result.matchedRouteJson, '[]');
      }
    }
  });
}
