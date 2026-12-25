import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_pipeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_raw_signal_continuity.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_validation_models.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_distance_proposal.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_observation_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_recovery_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/step_motion_gate.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_preprocessor_interface.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_distance_state_reducer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_environment_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_diagnostics.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_feature.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

final _origin = DateTime.utc(2026, 12, 14);
DateTime _at(int ms) => _origin.add(Duration(milliseconds: ms));
LatLng _point(double meters) => LatLng(meters / 111195, 0);
Position _fix(
  int ms,
  double meters, {
  double accuracy = 10,
  double speed = 3,
}) => Position(
  latitude: _point(meters).latitude,
  longitude: 0,
  timestamp: _at(ms),
  accuracy: accuracy,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 1,
  speed: speed,
  speedAccuracy: 1,
);

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Filter implements RecordGpsFilterPort {
  int resets = 0;
  bool applyMeasurement = true;
  @override
  final algorithm = GpsSmoothingMode.ekf4State;
  @override
  String get algorithmName => 'test';
  @override
  bool get usesBearingLedger => true;
  @override
  bool get usesSelectedDistance => true;
  @override
  void reset() => resets++;
  @override
  void seedAnchor({
    required LatLng point,
    double accuracyMeters = 5,
    double speedMs = 0,
    double? headingDeg,
  }) {}
  @override
  GpsSmoothingUpdate smoothAcceptedPoint({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required LatLng? previousSmoothedPoint,
    required LatLng? lastSmoothedRoutePoint,
    required double accuracyMeters,
    required double speedMs,
    double? speedAccuracyMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
    double? sensorHeadingDeg,
    bool resetAnchor = false,
  }) => GpsSmoothingUpdate(
    smoothedPoint: acceptedPoint,
    shouldAppendRoutePoint: speedMs > 0,
    isStationary: speedMs == 0,
    confidence: GpsConfidence.high,
    isMeasurementApplied: applyMeasurement,
  );
}

// Execute the real Record handlers and environment transitions with explicit
// filter admission; acquisition/storage are outside this policy regression.
class _Record {
  _Record({
    String activity = 'cycling',
    bool indoorMotion = false,
    RecordDistanceStateReducer reducer =
        const StandardRecordDistanceStateReducer(),
  }) {
    motionAvailable = indoorMotion;
    state = WorkoutSessionState(
      status: RecordingState.active,
      activityType: activity,
      trackingMode: indoorMotion ? 'indoor' : 'outdoor',
      environmentHint: indoorMotion ? 'indoor' : 'outdoor',
      recordingSource: indoorMotion ? 'step_fallback' : 'gps',
      gpsFallbackActive: indoorMotion,
      modeDecisionLocked: true,
      startedAt: _origin,
      currentLatLng: _point(0),
      smoothedCurrentLatLng: _point(0),
    );
    arbiter = AdaptiveSourceArbiter(activityType: activity);
    ledger = AdaptiveDistanceLedger(activityType: activity);
    ledger.updateSources(
      atUs: 0,
      gpsAvailable: !indoorMotion,
      motionAvailable: indoorMotion,
    );
    if (!indoorMotion) {
      arbiter.observeGps(
        capturedAt: _origin,
        receivedAt: _origin,
        valid: true,
        strong: true,
      );
      arbiter.resolve(
        now: _origin,
        environment: MeasurementEnvironment.outdoor,
        motionAvailable: false,
        active: true,
      );
      timeline.accepted(_origin);
      timeline.setDistanceAnchor(_point(0));
      pipeline.seedRoute(_point(0));
    } else {
      arbiter.resolve(
        now: _origin,
        environment: MeasurementEnvironment.indoor,
        motionAvailable: true,
        active: true,
      );
      timeline.requestAnchorReset();
    }
    final controller = WorkoutEnvironmentController();
    environment = RecordEnvironmentFeature(
      readState: () => state,
      publish: (next) => state = next,
      now: () => now,
      isMounted: () => true,
      motionAvailable: () => motionAvailable,
      arbiter: () => arbiter,
      gpsFilter: () => filter,
      controller: controller,
      requestGpsAnchorReset: timeline.requestAnchorReset,
      speedWindow: speed,
      refreshIndoorWatchdog: () {},
    );
    final coordinator = _Coordinator();
    feature = RecordGpsFeature(
      readState: () => state,
      publish: (next) => state = next,
      now: () => now,
      elapsedActiveUs: () => now.difference(_origin).inMicroseconds,
      energyClockRunning: () => true,
      refreshDefaultMotion: () {},
      ledger: () => ledger,
      sourceArbiter: () => arbiter,
      gpsFilter: () => filter,
      lastRouteSnapshotTime: () => now,
      onIodPosition: (_) {},
      reconcileDistanceSource: environment.reconcile,
      flushRouteBuffer: ({bool force = false}) {},
      computeCalories: ({
        double? distanceMeters,
        int? durationSec,
        WorkoutSessionState? snapshot,
      }) {
        calorieSnapshot = snapshot ?? state;
        return (value: calorieValue, available: calorieValue > 0);
      },
      captureLapSplits: (_) => [],
      gpsTimeline: timeline,
      gpsEvidence: evidence,
      gpsObservationPolicy: const DefaultRecordGpsObservationPolicy(),
      gpsEvaluator: const DefaultRecordGpsEvaluator(),
      gpsCredit: const DefaultRecordGpsCredit(),
      gpsDistanceProposal: const RecordGpsDistanceProposal(),
      gpsDiagnostics: RecordGpsDiagnostics(
        coordinator: coordinator,
        pipeline: pipeline,
        session: () => state,
        lastGpsReceived: () => timeline.lastReceivedAt,
        now: () => now,
      ),
      gpsPipeline: pipeline,
      rawSignalContinuity: GpsRawSignalContinuity(gapThresholdSec: 5),
      speedWindow: speed,
      motionAccounting: WorkoutMotionAccounting(),
      stepMotionGate: StepMotionGate(),
      trackingEngine: const WorkoutTrackingEngine(),
      environmentController: controller,
      recordingCoordinator: coordinator,
      distanceStateReducer: reducer,
    );
  }
  late WorkoutSessionState state;
  WorkoutSessionState? calorieSnapshot;
  int calorieValue = 0;
  bool motionAvailable = false;
  late final AdaptiveSourceArbiter arbiter;
  late final AdaptiveDistanceLedger ledger;
  late final RecordEnvironmentFeature environment;
  late final RecordGpsFeature feature;
  final timeline = RecordGpsTimeline();
  final pipeline = GpsPipeline();
  final evidence = RecordGpsEvidence();
  final filter = _Filter();
  final speed = RecordSpeedWindow();
  DateTime now = _origin;
  void add(Position fix, {Duration receiptDelay = Duration.zero}) {
    now = fix.timestamp.add(receiptDelay);
    feature.onPosition(fix);
  }
}

class _DistanceReducer extends Fake implements RecordDistanceStateReducer {
  int gpsCalls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #acceptGps) {
      gpsCalls++;
      final next = Function.apply(
        const StandardRecordDistanceStateReducer().acceptGps,
        [],
        invocation.namedArguments,
      ) as WorkoutSessionState;
      return next.copyWith(recordingSource: 'injected-gps');
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  test('GPS calorie snapshot preserves injected reducer and calculator', () {
    final reducer = _DistanceReducer();
    final record = _Record(reducer: reducer)..calorieValue = 7;
    record.add(_fix(1000, 3), receiptDelay: const Duration(milliseconds: 90));
    expect(reducer.gpsCalls, 1);
    expect(record.calorieSnapshot!.recordingSource, 'injected-gps');
    expect(
      record.calorieSnapshot!.gpsDistanceMeters,
      record.state.gpsDistanceMeters,
    );
    expect(record.state.caloriesBurned, 7);
    expect(record.state.liveCaloriesAvailable, isTrue);
  });

  for (final activity in ['walking', 'running', 'cycling']) {
    test('$activity GPS calories use current accepted source totals', () {
      final record = _Record(activity: activity);
      record.add(_fix(1000, 3), receiptDelay: const Duration(milliseconds: 90));
      expect(record.state.gpsDistanceMeters, greaterThan(0));
      final snapshot = record.calorieSnapshot!;
      expect(snapshot.distanceMeters, record.state.distanceMeters);
      expect(snapshot.gpsDistanceMeters, record.state.gpsDistanceMeters);
      expect(snapshot.stepDistanceMeters, record.state.stepDistanceMeters);
      expect(snapshot.movingTimeSeconds, record.state.movingTimeSeconds);
    });
  }

  test('confident acceleration below maximum speed remains rejected', () {
    final stream = TrajectoryPreprocessor.forActivity(
      'cycling',
    ).createStreamingSession(enableQualityGate: false, enableShadowMode: false);
    for (var i = 0; i < 2; i++) {
      expect(
        stream
            .processSample(
              TrajectoryRawSample(
                index: i,
                timestamp: _at(i * 1000),
                point: _point(i * 3),
                accuracyMeters: 0.05,
                sensorSpeedMs: 3,
              ),
            )
            .isAccepted,
        true,
      );
    }
    final spike = stream.processSample(
      TrajectoryRawSample(
        index: 2,
        timestamp: _at(2000),
        point: _point(18),
        accuracyMeters: 0.05,
        sensorSpeedMs: 15,
      ),
    );
    expect(spike.isAccepted, false);
    expect(
      spike.qualityFlags,
      contains(TrajectoryQualityFlag.accelerationSpike),
    );
  });

  test(
    'indoor motion owner ignores stationary skips after a prior outdoor route',
    () {
      final r = _Record(activity: 'walking');
      r.motionAvailable = true;
      r.state = r.state.copyWith(environmentHint: 'indoor');
      r.add(_fix(1000, 0.1, accuracy: 15, speed: 0));
      expect(r.state.recordingSource, 'step_fallback');
      expect(r.state.isStationaryByGps, false);
      r.state = r.state.copyWith(speedKmh: 4.5, isStationaryByGps: false);
      r.add(_fix(2000, 0.2, accuracy: 15, speed: 0));
      expect(r.state.recordingSource, 'step_fallback');
      expect(r.state.speedKmh, 4.5);
      expect(r.state.isStationaryByGps, false);
      expect(r.pipeline.routePoints, [_point(0)]);
    },
  );

  test('trajectory admission noisy 1Hz cycling stays admitted within position uncertainty', () {
    final stream = TrajectoryPreprocessor.forActivity(
      'cycling',
    ).createStreamingSession(enableQualityGate: false, enableShadowMode: false);
    final arbiter = AdaptiveSourceArbiter(activityType: 'cycling');
    for (var i = 0; i < 12; i++) {
      // True speed 3m/s, alternating +/-5m horizontal noise.
      final result = stream.processSample(
        TrajectoryRawSample(
          index: i,
          timestamp: _at(i * 1000),
          point: _point(3 * i + (i.isEven ? -5 : 5)),
          accuracyMeters: i.isEven ? 8 : 14,
          sensorSpeedMs: 3,
        ),
      );
      expect(
        result.qualityFlags,
        isNot(contains(TrajectoryQualityFlag.accelerationSpike)),
        reason: 'fix $i',
      );
      expect(result.isAccepted, true, reason: 'fix $i');
      arbiter.observeGps(
        capturedAt: result.timestamp,
        receivedAt: result.timestamp,
        valid: result.isAccepted,
        strong: true,
      );
      expect(
        arbiter.resolve(
          now: result.timestamp,
          environment: MeasurementEnvironment.outdoor,
          motionAvailable: false,
          active: true,
        ),
        DistanceSource.gps,
      );
    }
  });

  test(
    'trajectory admission keeps malformed, native speed and confident teleport safety gates',
    () {
      for (final accuracy in [0.0, -1.0, double.nan, double.infinity]) {
        final stream = TrajectoryPreprocessor.forActivity('cycling')
            .createStreamingSession(
              enableQualityGate: false,
              enableShadowMode: false,
            );
        expect(
          stream
              .processSample(
                TrajectoryRawSample(
                  index: 0,
                  timestamp: _origin,
                  point: _point(0),
                  accuracyMeters: accuracy,
                ),
              )
              .isAccepted,
          false,
        );
      }
      for (final speed in [100.0, double.nan, double.infinity]) {
        final detector = TrajectoryOutlierDetector(
          limits: KinematicLimits.cycling(),
        );
        expect(
          detector
              .evaluateStreamingPoint(
                candidate: TrajectoryRawSample(
                  index: 0,
                  timestamp: _origin,
                  point: _point(0),
                  accuracyMeters: 5,
                  sensorSpeedMs: speed,
                ),
                previousAcceptedPoint: null,
                twoPointsAgoAccepted: null,
                rawTimeSincePreviousSampleSec: null,
              )
              .isAccepted,
          false,
        );
      }
      final stream = TrajectoryPreprocessor.forActivity('cycling')
          .createStreamingSession(
            enableQualityGate: false,
            enableShadowMode: false,
          );
      stream.processSample(
        TrajectoryRawSample(
          index: 0,
          timestamp: _origin,
          point: _point(0),
          accuracyMeters: 5,
          sensorSpeedMs: 3,
        ),
      );
      final teleport = stream.processSample(
        TrajectoryRawSample(
          index: 1,
          timestamp: _at(1000),
          point: _point(200),
          accuracyMeters: 5,
          sensorSpeedMs: 3,
        ),
      );
      expect(teleport.isAccepted, false);
      expect(teleport.qualityFlags, contains(TrajectoryQualityFlag.speedSpike));
    },
  );

  for (final accuracy in [10.0, 1.0]) {
    test(
      'cycling reversal at accuracy $accuracy distinguishes jitter and multipath',
      () {
        final decision = const WorkoutTrackingEngine().evaluateGpsUpdate(
          position: _fix(2000, 2, accuracy: accuracy),
          activityType: 'cycling',
          routePoints: [_point(0), _point(10)],
          currentLatLng: _point(10),
          distanceAnchorPoint: _point(10),
          lastAcceptedPositionTime: _at(1000),
          rawGpsGapDurationSec: 0,
          shouldResetAnchorOnResume: false,
        );
        expect(decision.reason == GpsRejectReason.headingSpike, accuracy == 1);
      },
    );
  }

  test(
    'single soft reject retains source, filter and anchor but refuses its edge',
    () {
      final r = _Record(activity: 'running');
      r.add(_fix(1000, 3, accuracy: 120));
      expect(r.state.recordingSource, 'gps');
      expect(r.filter.resets, 0);
      expect(r.timeline.needsAnchorReset, false);
      expect(r.timeline.lastAcceptedCapture, _origin);
      expect(r.pipeline.routePoints, [_point(0)]);
      expect(r.ledger.distanceMeters, 0);
      r.add(_fix(2000, 6, accuracy: 5));
      expect(
        r.ledger.distanceMeters,
        0,
        reason: 'Never bridge the rejected interval',
      );
      expect(r.pipeline.routeSegments, hasLength(2));
      r.add(_fix(3000, 9, accuracy: 5));
      expect(r.ledger.distanceMeters, greaterThan(0));
      expect(r.pipeline.routeSegments.last, hasLength(2));
    },
  );

  test('single adaptive GNSS correction rejection retains filter state and refuses distance', () {
    final r = _Record();
    r.filter.applyMeasurement = false;
    r.add(_fix(1000, 3, accuracy: 5));
    expect(r.state.recordingSource, 'gps');
    expect(r.filter.resets, 0);
    expect(r.timeline.needsAnchorReset, false);
    expect(r.pipeline.routePoints, [_point(0)]);
    expect(r.ledger.distanceMeters, 0);
  });

  test('sustained rejected GPS and real timeout reset the source boundary', () {
    final r = _Record();
    for (var i = 1; i <= 6; i++) {
      r.add(_fix(i * 1000, i * 3, accuracy: 120));
    }
    expect(r.state.recordingSource, 'unavailable');
    expect(r.filter.resets, 1);
    expect(r.timeline.needsAnchorReset, true);
    final outage = _Record();
    outage.now = _at(6000);
    outage.environment.reconcile();
    expect(outage.state.recordingSource, 'unavailable');
    expect(outage.timeline.needsAnchorReset, true);
  });

  test(
    'indoor stationary GPS never steals gait ownership or adds route anchors',
    () {
      final r = _Record(activity: 'walking', indoorMotion: true);
      for (var i = 1; i <= 12; i++) {
        r.add(_fix(i * 1000, i.isEven ? 1 : -1, accuracy: 15, speed: 0));
        expect(r.state.recordingSource, 'step_fallback', reason: 'fix $i');
        expect(r.pipeline.routePoints, isEmpty, reason: 'fix $i');
      }
      r.state = r.state.copyWith(environmentHint: 'outdoor');
      r.add(_fix(13000, 5, accuracy: 5, speed: 2));
      r.add(_fix(14000, 7, accuracy: 5, speed: 2));
      expect(r.state.recordingSource, 'gps');
      expect(r.evidence.count, 14);
    },
  );

  test(
    'failed stationary zero-distance credit does not invent a route break',
    () {
      final ledger = AdaptiveDistanceLedger(activityType: 'cycling');
      ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
      final request = RecordGpsCreditRequest(
        position: _fix(2000, 0, speed: 0),
        proposedMeters: 0,
        breakRoute: false,
        gpsGapDurationSec: 0,
        speedDistanceMeters: null,
        recoveringFromSteps: false,
        precedingStationaryFix: null,
        lastAcceptedCapture: _at(1000),
        rawGapDurationSec: 0,
        activityType: 'cycling',
        algorithm: GpsSmoothingMode.ekf4State,
        usesSelectedDistance: true,
        startedAt: _origin,
        receivedAt: _at(2000),
      );
      const port = DefaultRecordGpsCredit();
      port.credit(request: request, ledger: ledger);
      expect(port.credit(request: request, ledger: ledger).breakRoute, false);
    },
  );

  for (final speed in [0.6, 1.0, 1.5]) {
    test('gps_analysis cycling at $speed m/s is not invalid for slow pace', () {
      final analysis = const WorkoutTrackingEngine().analyzeGpsWorkout(
        GpsWorkoutAnalysisInput(
          rawPositions: [
            for (var i = 0; i <= 31; i++)
              _fix(i * 1000, i * speed, accuracy: 5, speed: speed),
          ],
          activityType: 'cycling',
          totalDurationSec: 31,
          fallbackDistanceMeters: 0,
        ),
      );
      expect(
        analysis.flaggedSegments.where((s) => s.reason == 'pace_too_slow'),
        isEmpty,
      );
      expect(analysis.invalidDistanceKm, 0);
    });
  }

  test(
    'gps_analysis 50ms tail has no pace verdict but retains accuracy flags',
    () {
      for (final accuracy in [5.0, 80.0]) {
        final analysis = const WorkoutTrackingEngine().analyzeGpsWorkout(
          GpsWorkoutAnalysisInput(
            rawPositions: [
              _fix(0, 0, accuracy: accuracy),
              _fix(50, 0.01, accuracy: accuracy),
            ],
            activityType: 'running',
            totalDurationSec: 1,
            fallbackDistanceMeters: 0,
          ),
        );
        expect(
          analysis.flaggedSegments.where((s) => s.reason.startsWith('pace_')),
          isEmpty,
        );
        expect(
          analysis.flaggedSegments.any((s) => s.reason == 'low_gps_accuracy'),
          accuracy == 80,
        );
      }
    },
  );

  test('normal reanchor does not relabel acquisition as recovery', () {
    const policy = DefaultRecordGpsObservationPolicy();
    expect(
      policy.archiveSource(
        isSignalWeak: false,
        requiresAnchorReset: true,
        isFutureCapture: false,
      ),
      'geolocator_position_stream',
    );
    expect(
      policy.archiveSource(
        isSignalWeak: true,
        requiresAnchorReset: false,
        isFutureCapture: false,
      ),
      'geolocator_position_stream_recovery',
    );
  });

  test(
    'rescue policy rejects even slightly future captures without dropping fresh bursts',
    () {
      const policy = RecordGpsRecoveryPolicy();
      expect(
        policy.isEligibleRescue(
          fix: _fix(1001, 0),
          now: _at(1000),
          startedAt: _origin,
          lastRawCapture: _at(990),
        ),
        false,
      );
      expect(
        policy.isEligibleRescue(
          fix: _fix(1000, 0),
          now: _at(1000),
          startedAt: _origin,
          lastRawCapture: _at(990),
        ),
        true,
      );
    },
  );

  test(
    'ledger-rejected GPS edge publishes zero live speed and clears pre-break speed window',
    () {
      final h = _Record(activity: 'cycling');
      // 1. Accepted fast edges (~18 km/h = 5 m/s) populate the live speed window.
      h.add(_fix(1000, 5, speed: 5));
      h.add(_fix(2000, 10, speed: 5));
      expect(h.speed.sampleCount, 2);
      expect(h.state.speedKmh, closeTo(18.0, 0.5));

      // 2. Ledger rejects the next positive edge (acceleration spike > 6 m/s^2)
      //    while RecordGpsFeature has already set shouldAddDistance = true.
      //    Rejected edge must publish 0 km/h and clear prior speed window samples.
      h.ledger.rejectThrough(2500000, offered: DistanceSource.gps);
      h.add(_fix(3000, 15, speed: 5));
      expect(h.state.speedKmh, 0);
      expect(h.speed.sampleCount, 0);

      // 3. Subsequent slower accepted edge (~7.2 km/h = 2 m/s) reflects only
      //    post-break movement with no contamination from the 18 km/h pre-break samples.
      h.add(_fix(4000, 17, speed: 2));
      expect(h.speed.sampleCount, 1);
      expect(h.state.speedKmh, closeTo(7.2, 0.5));
    },
  );
}
