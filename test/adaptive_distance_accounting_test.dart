import 'dart:convert';

import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5, 10);
  DateTime at(int seconds) => origin.add(Duration(seconds: seconds));

  test(
    'both native platforms share step fallback and prefer actual native metres',
    () {
      for (final source in [
        StepSensorSource.iosCoreMotion,
        StepSensorSource.androidStepCounter,
      ]) {
        final authority = NativeStepDistanceAuthority();
        authority.changeLane('step_fallback', at(0));
        WorkoutStepUpdate count(int second, int steps, {double? meters}) =>
            WorkoutStepUpdate(
              totalSessionSteps: steps,
              activeSessionSteps: steps,
              deltaSteps: 0,
              currentCadenceSpm: 180,
              avgCadenceSpm: 0,
              timestamp: at(second),
              capturedAt: at(second),
              source: source,
              isPaused: false,
              nativeDistanceDeltaMeters: meters,
              nativeDistanceStartedAt: meters == null ? null : at(second - 1),
            );
        double? accept(WorkoutStepUpdate u) => authority.accept(
          u,
          lane: 'step_fallback',
          activityType: 'running',
          active: true,
          receivedAt: u.timestamp,
          metersPerStep: 1.2,
        );
        expect(accept(count(1, 0)), isNull);
        expect(
          accept(count(2, 3, meters: 4)),
          source == StepSensorSource.iosCoreMotion ? 4 : closeTo(3.6, 1e-12),
          reason: 'native metres replace, never add to 3×1.2',
        );
        expect(accept(count(3, 6)), closeTo(3.6, 1e-12));
        expect(
          accept(count(4, 0)),
          isNull,
          reason: 'reset anchors a new counter epoch',
        );
        expect(accept(count(5, 3)), closeTo(3.6, 1e-12));
      }
    },
  );

  WorkoutStepUpdate update(
    int seconds, {
    double? meters,
    int steps = 0,
    StepSensorSource source = StepSensorSource.iosCoreMotion,
    bool paused = false,
  }) => WorkoutStepUpdate(
    totalSessionSteps: steps,
    activeSessionSteps: steps,
    deltaSteps: 0,
    currentCadenceSpm: 0,
    avgCadenceSpm: 0,
    timestamp: at(seconds),
    capturedAt: at(seconds),
    isPaused: paused,
    source: source,
    nativeDistanceDeltaMeters: meters,
    nativeDistanceStartedAt: meters == null ? null : at(seconds - 1),
  );

  double? accept(
    NativeStepDistanceAuthority authority,
    int seconds, {
    double? meters,
    int steps = 0,
    String? lane = 'step_fallback',
    String activity = 'Running',
    StepSensorSource source = StepSensorSource.iosCoreMotion,
    bool active = true,
    bool paused = false,
    int receivedDelaySeconds = 0,
  }) => authority.accept(
    update(
      seconds,
      meters: meters,
      steps: steps,
      source: source,
      paused: paused,
    ),
    lane: lane,
    activityType: activity,
    active: active,
    receivedAt: at(seconds + receivedDelaySeconds),
  );

  group('native indoor distance interval custody', () {
    test('counts native metres once, including zero-step distance updates', () {
      final authority = NativeStepDistanceAuthority()
        ..changeLane('step_fallback', at(0));
      expect(accept(authority, 1), isNull); // Anchor: service baseline.
      expect(accept(authority, 2, meters: 4.5, steps: 5), 4.5);
      expect(accept(authority, 3, meters: 0.75, steps: 5), 0.75);
      expect(accept(authority, 3, meters: 0.75, steps: 5), isNull);
      expect(accept(authority, 4, meters: 1, steps: 7), 1);
      expect(accept(authority, 5, meters: 0, steps: 7), isNull);
      expect(accept(authority, 6, meters: 2, steps: 9), 2);
      expect(authority.acceptedStart, at(5));
    });

    test(
      'GPS captures retain the native baseline across active lane switches',
      () {
        final authority = NativeStepDistanceAuthority()
          ..changeLane('gps', at(0));
        expect(accept(authority, 1, lane: 'gps'), isNull);
        expect(accept(authority, 2, lane: 'gps', meters: 12), isNull);
        authority.changeLane('step_fallback', at(3));
        // The ledger, not a lane reset, rejects any GPS overlap.
        expect(accept(authority, 4, meters: 15), 15);
        expect(accept(authority, 5, meters: 2), 2);
        authority.changeLane('gps', at(6));
        expect(accept(authority, 7, lane: 'gps', meters: 4), isNull);
        authority.changeLane('step_fallback', at(8));
        expect(accept(authority, 9, meters: 5), 5);
        expect(accept(authority, 10, meters: 3), 3);
      },
    );

    test('pause, late captures and future captures cannot bridge gaps', () {
      final authority = NativeStepDistanceAuthority()
        ..changeLane('step_fallback', at(0));
      expect(accept(authority, 1), isNull);
      expect(accept(authority, 2, meters: 4), 4);
      authority.changeLane(null, at(3));
      expect(accept(authority, 4, meters: 12, lane: null), isNull);
      authority.resume(at(6));
      authority.changeLane('step_fallback', at(6));
      expect(
        accept(authority, 5, meters: 100, receivedDelaySeconds: 2),
        isNull,
      ); // Capture before resume; cannot mutate the baseline.
      expect(accept(authority, 7, meters: 100), isNull);
      expect(accept(authority, 8, meters: 3), 3);
      // Timestamp ahead of receipt is not an accepted observation.
      expect(
        authority.accept(
          update(11, meters: 200),
          lane: 'step_fallback',
          activityType: 'Running',
          active: true,
          receivedAt: at(10),
        ),
        isNull,
      );
      expect(accept(authority, 12, meters: 20), isNull);
      expect(accept(authority, 13, meters: 2), 2);
    });

    test(
      'native metres need valid custody and Cycling rejects every pedometer',
      () {
        final authority = NativeStepDistanceAuthority()
          ..changeLane('step_fallback', at(0));
        expect(
          accept(
            authority,
            1,
            source: StepSensorSource.androidStepCounter,
            activity: 'Running',
          ),
          isNull,
        );
        expect(
          accept(
            authority,
            2,
            meters: 6,
            source: StepSensorSource.androidStepCounter,
          ),
          isNull,
        );
        expect(accept(authority, 3, meters: 50), isNull);
        expect(accept(authority, 4, meters: 2), 2);
        expect(accept(authority, 5, meters: 8, activity: 'Cycling'), isNull);
        expect(accept(authority, 6, meters: 8), isNull);
        expect(accept(authority, 7, meters: double.nan), isNull);
        expect(accept(authority, 8, meters: double.infinity), isNull);
        expect(accept(authority, 9, meters: 1), 1);
      },
    );

    test(
      'source changes and a new workout cannot borrow old native anchors',
      () {
        final authority = NativeStepDistanceAuthority()
          ..changeLane('step_fallback', at(0));
        expect(accept(authority, 1), isNull);
        expect(accept(authority, 2, meters: 3), 3);
        expect(
          accept(authority, 3, source: StepSensorSource.forestOak),
          isNull,
        );
        expect(accept(authority, 4, meters: 6), isNull);
        expect(accept(authority, 5, meters: 2), 2);
        authority.reset();
        authority.changeLane('step_fallback', at(6));
        expect(accept(authority, 7, meters: 100), isNull);
        expect(accept(authority, 8, meters: 4), 4);
      },
    );
  });

  test(
    'saved distance comes from the live GPS/native ledger, not route display',
    () {
      final state = WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Walking',
        trackingMode: 'indoor',
        recordingSource: 'step_fallback',
        durationSeconds: 120,
        distanceMeters: 50,
        gpsDistanceMeters: 40,
        stepDistanceMeters: 10,
      );
      final finalization = const WorkoutSessionFinalizer().finalize(
        state: state,
        userId: 'test-user',
        finishedAt: at(120),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: 0.7,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: const [],
        // The 100+ metre display segment is not accepted GPS distance.
        filteredRouteSegments: const [
          [LatLng(10, 106), LatLng(10, 106.001)],
        ],
      );
      expect(finalization.session.distanceKm, closeTo(0.05, 1e-12));
      final audit =
          jsonDecode(finalization.session.routeMatchMetricsJson)
              as Map<String, dynamic>;
      expect(audit['step_distance_m'], 10);
      expect(audit['gps_live_distance_m'], 40);
      expect(
        audit['distance_selection_policy'],
        'segmented_gps_plus_step_distance',
      );
      expect(audit.containsKey('step_length_fallback'), isFalse);
      expect(audit['step_distance_source'], 'ios_core_motion_device_estimate');
      expect(audit['distance_authority_version'], 1);
      expect(audit['distance_owner_total_m'], 50);
    },
  );

  test(
    'raw GPS observations do not override a mixed native-distance policy',
    () {
      final state = WorkoutSessionState(
        status: RecordingState.stopping,
        activityType: 'Running',
        trackingMode: 'outdoor',
        recordingSource: 'gps',
        durationSeconds: 120,
        distanceMeters: 60,
        gpsDistanceMeters: 50,
        stepDistanceMeters: 10,
        stepCount: 12,
      );
      final finalization = const WorkoutSessionFinalizer().finalize(
        state: state,
        userId: 'test-user',
        finishedAt: at(120),
        caloriesBurned: 0,
        fallbackStrideLengthMeters: 0.7,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: [
          Position(
            latitude: 10,
            longitude: 106,
            timestamp: at(60),
            accuracy: 5,
            altitude: 0,
            altitudeAccuracy: 5,
            heading: 0,
            headingAccuracy: 5,
            speed: 1,
            speedAccuracy: 1,
          ),
        ],
        filteredRouteSegments: const [],
      );
      expect(finalization.session.distanceKm, closeTo(0.06, 1e-12));
      final audit =
          jsonDecode(finalization.session.routeMatchMetricsJson)
              as Map<String, dynamic>;
      expect(
        audit['distance_selection_policy'],
        'segmented_gps_plus_step_distance',
      );
      expect(audit['step_distance_m'], 10);
      expect(audit['gps_live_distance_m'], 50);
      expect(audit['distance_owner_total_m'], 60);
    },
  );
}
