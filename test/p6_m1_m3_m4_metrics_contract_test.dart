import 'dart:async';
import 'dart:convert';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/ios_live_activity_service.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_record_entry.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_metrics_calculator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLocations implements LocationTrackingService {
  final fixes = StreamController<Position>.broadcast(sync: true);
  bool failStartup = false;

  void emit(Position position) => fixes.add(position);

  @override
  Future<void> startTracking(String activityType) async {
    if (failStartup) throw StateError('step-only test startup');
  }

  @override
  Stream<Position> get positionStream => fixes.stream;

  @override
  Future<Position?> getLastKnownPosition() async => null;

  @override
  Future<Position?> getCurrentPositionWithTimeout({
    Position? fallback,
    Duration timeout = const Duration(seconds: 4),
  }) async => null;

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSteps implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast(sync: true);
  bool _cadenceAvailable = false;

  void emit(WorkoutStepUpdate update) {
    _cadenceAvailable = update.isCadenceAvailable;
    events.add(update);
  }

  @override
  bool get isCadenceAvailable => _cadenceAvailable;

  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}

  @override
  void pauseTracking([DateTime? timestamp]) {}

  @override
  void resumeTracking([DateTime? timestamp]) {}

  @override
  Future<void>? flushPendingWalkingSteps() => null;

  @override
  void stopTracking() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoRemote
    implements
        RawTrackingRemoteDataSource,
        WorkoutRemoteDataSource,
        WorkoutProcessingRemoteDataSource {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryWorkoutRepository implements WorkoutRepository {
  final saved = <WorkoutSession>[];

  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved.add(session);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryIodStorage extends IodExperimentStorage {
  @override
  Future<void> appendRecord(IodRecordEntry entry) async {}
}

class _IosLiveActivityOnHost extends IosLiveActivityService {
  @override
  bool get isSupportedPlatform => true;
}

class _RecordHarness {
  _RecordHarness(
    this.tester, {
    DateTime? origin,
    bool failGpsStartup = false,
    bool simulateIosLiveActivity = false,
  }) : origin = origin ?? DateTime.utc(2026, 12, 1, 8, 0, 0),
       wallStart = tester.binding.clock.now() {
    locations.failStartup = failGpsStartup;
    final remote = _NoRemote();
    final iod = IodSensorAcquisitionService(
      now: now,
      nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
    );
    coordinator = WorkoutRecordingCoordinator(
      rawTracking: remote,
      workoutRemote: remote,
      processingRemote: remote,
      currentUserId: () => null,
      snapshotClock: now,
      persistGps: (LocalGPSPoint point) async => rawGps.add(point),
      persistStep: (LocalStepInterval interval) async => rawSteps.add(interval),
    );
    container = ProviderContainer(
      overrides: [
        currentUserIdProvider.overrideWith((ref) => profileOwner),
        if (simulateIosLiveActivity)
          iosLiveActivityServiceProvider.overrideWithValue(
            _IosLiveActivityOnHost(),
          ),
        metricUnitsPreferenceProvider.overrideWith((ref) => true),
        workoutRepositoryProvider.overrideWithValue(repository),
        workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
        locationTrackingServiceProvider.overrideWithValue(locations),
        stepTrackingServiceProvider.overrideWithValue(steps),
        workoutRecordingClockProvider.overrideWithValue((
          now: now,
          stopwatch: tester.binding.clock.stopwatch,
        )),
        iodAcquisitionServiceProvider.overrideWithValue(iod),
        iodStorageProvider.overrideWithValue(_MemoryIodStorage()),
      ],
    );
    // Mock sensors_plus platform channels used by IOD acquisition service.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final suffix in const [
      'method',
      'user_accel',
      'magnetometer',
      'gyroscope',
      'barometer',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel('dev.fluttercommunity.plus/sensors/$suffix'),
        (_) async => null,
      );
    }

    // Keep autoDispose workoutSessionProvider alive across async pumps.
    container.listen(workoutSessionProvider, (_, _) {});
  }

  final WidgetTester tester;
  final DateTime origin;
  final DateTime wallStart;
  final locations = _FakeLocations();
  final steps = _FakeSteps();
  final repository = _MemoryWorkoutRepository();
  final rawGps = <LocalGPSPoint>[];
  final rawSteps = <LocalStepInterval>[];
  late final WorkoutRecordingCoordinator coordinator;
  late final ProviderContainer container;
  int wallOffsetMs = 0;
  String? profileOwner;

  Duration elapsed() => tester.binding.clock.now().difference(wallStart);

  DateTime now() =>
      origin.add(elapsed() + Duration(milliseconds: wallOffsetMs));

  WorkoutSessionNotifier get notifier =>
      container.read(workoutSessionProvider.notifier);

  WorkoutSessionState get state => container.read(workoutSessionProvider);

  Future<void> start(String activityType) async {
    notifier.startWorkout(activityType);
    await tester.pump(Duration.zero);
  }

  Future<void> completeLifecycle(Future<void> operation) async {
    var completed = false;
    final settled = operation.whenComplete(() => completed = true);
    for (var turn = 0; turn < 12 && !completed; turn++) {
      await tester.pump(Duration.zero);
      if (!completed) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      }
    }
    expect(completed, isTrue, reason: 'Lifecycle operation did not settle');
    await settled;
  }

  Future<void> pause() => completeLifecycle(notifier.pauseWorkout());
  Future<void> resume() => completeLifecycle(notifier.resumeWorkout());
  Future<void> stop() => completeLifecycle(notifier.stopWorkout());

  Future<void> pumpMs(int ms) async {
    await tester.pump(Duration(milliseconds: ms));
  }

  Position gpsAt({
    required double northMeters,
    double speed = 3.0,
    double accuracy = 5.0,
    double speedAccuracy = 0.2,
    DateTime? timestamp,
    double? latitude,
    double longitude = 106.7009,
  }) {
    const baseLat = 10.7769;
    return Position(
      latitude: latitude ?? baseLat + northMeters / 111320.0,
      longitude: longitude,
      timestamp: timestamp ?? now(),
      accuracy: accuracy,
      altitude: 10.0,
      altitudeAccuracy: 1.0,
      heading: 0.0,
      headingAccuracy: 5.0,
      speed: speed,
      speedAccuracy: speedAccuracy,
    );
  }

  Future<void> dispose() async {
    container.dispose();
    await locations.fixes.close();
    await steps.events.close();
  }
}

UserProfile _makeProfile({double weightKg = 75.0, String gender = 'male'}) {
  final epoch = DateTime.utc(2026, 1, 1);
  return UserProfile(
    id: 'profile-1',
    userId: 'user-test',
    weightKg: weightKg,
    heightCm: 175.0,
    gender: gender,
    createdAt: epoch,
    updatedAt: epoch,
  );
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Record keeps invalid GNSS coordinates outside measurement', (
    tester,
  ) async {
    final h = _RecordHarness(tester);
    try {
      await h.start('Cycling');
      await h.pumpMs(50);
      h.locations.emit(h.gpsAt(northMeters: 0, latitude: 91));
      await h.pumpMs(1000);
      h.locations.emit(h.gpsAt(northMeters: 0, longitude: double.infinity));
      await h.pumpMs(1000);
      expect(h.state.currentLatLng, isNull);
      expect(h.state.routePoints, isEmpty);
      expect(h.rawGps.map((point) => point.latitude), [91.0]);

      final first = h.gpsAt(northMeters: 0, latitude: 0, longitude: 180);
      h.locations.emit(first);
      await h.pumpMs(1000);
      expect(h.state.currentLatLng, const LatLng(0, 180));

      await h.pause();
      await h.pumpMs(1000);
      h.locations.emit(h.gpsAt(northMeters: 0, longitude: 181));
      expect(h.state.currentLatLng, const LatLng(0, 180));
      await h.resume();
      await h.pumpMs(1000);
      h.locations.emit(h.gpsAt(northMeters: 0, latitude: 0, longitude: -180));
      await h.pumpMs(1000);
      expect(h.state.currentLatLng, const LatLng(0, -180));
      expect(h.state.distanceMeters, 0);
      await h.stop();
      final saved = h.repository.saved.last;
      expect(saved.distanceKm, 0);
      final audit = jsonDecode(saved.routeMatchMetricsJson) as Map;
      expect(audit['raw_gps_fix_count'], 3);
    } finally {
      await h.dispose();
    }
  });

  testWidgets('Record archives fixes with invalid horizontal accuracy', (
    tester,
  ) async {
    final h = _RecordHarness(tester);
    try {
      await h.start('Running');
      for (final accuracy in [-1.0, double.nan, double.infinity]) {
        await h.pumpMs(1000);
        h.locations.emit(h.gpsAt(
          northMeters: 0,
          accuracy: accuracy,
          timestamp: accuracy.isInfinite
              ? h.now().add(const Duration(milliseconds: 50))
              : null,
        ));
        expect(h.state.currentLatLng, isNull);
        expect(h.state.routePoints, isEmpty);
      }
      expect(h.rawGps, hasLength(3));
      expect(h.rawGps.map((point) => point.accuracy), everyElement(isNull));
      expect(
        h.rawGps.map((point) => point.deviceSource),
        everyElement(contains('_invalid_horizontal_accuracy')),
      );
      final futureSource = h.rawGps.last.deviceSource!;
      expect(futureSource, endsWith('_future_at_receipt'));
      expect(futureSource.length, lessThanOrEqualTo(64));
      await h.pumpMs(1000);
      final valid = h.gpsAt(northMeters: 0, accuracy: 0);
      h.locations.emit(valid);
      expect(
        h.state.currentLatLng,
        LatLng(valid.latitude, valid.longitude),
      );
      await h.stop();
      final saved = h.repository.saved.last;
      expect(saved.distanceKm, 0);
      final audit = jsonDecode(saved.routeMatchMetricsJson) as Map;
      expect(audit['raw_gps_fix_count'], 4);
    } finally {
      await h.dispose();
    }
  });

  testWidgets(
    'Walking uses owner height prior regardless of cadence and abstains when invalid',
    (tester) async {
      // Pratama Eq. (3) gives 0.415 × 1.75 and 0.413 × 1.75 m per step.
      for (final (owner, gender, expected) in [
        ('local_user', 'male', 0.72625),
        ('local_user', 'female', 0.72275),
        ('prior-user', 'female', null),
        ('local_user', null, null),
      ]) {
        final h = _RecordHarness(tester, failGpsStartup: true);
        try {
          h.notifier.setUserProfile(
            profileUserId: owner,
            heightCm: 175,
            gender: gender,
          );
          await h.start('Walking');
          await h.pumpMs(1000);
          final stride = expected ?? 0.0;
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 8,
              activeSessionSteps: 8,
              deltaSteps: 8,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
            ),
          );
          expect(h.state.distanceMeters, closeTo(8 * stride, 1e-9));
          expect(h.state.stepCount, 8);
          await h.stop();
          final saved = h.repository.saved.last;
          expect(saved.distanceKm, closeTo(8 * stride / 1000, 1e-9));
          expect(saved.steps, 8);
          final audit = jsonDecode(saved.routeMatchMetricsJson) as Map;
          expect(audit['step_distance_m'], closeTo(8 * stride, 1e-9));
          expect(
            audit['step_length_source'],
            expected != null ? 'pratama_2012_eq3' : 'unavailable',
          );
        } finally {
          await h.dispose();
        }
      }
    },
  );

  group('Slice 2 — P6-M1: Finalizer Stale Kcal & Weight Provenance Snapshot', () {
    const finalizer = WorkoutSessionFinalizer();
    const engine = WorkoutTrackingEngine();
    final t0 = DateTime.utc(2026, 12, 1, 8, 0, 0);

    List<Position> makeRawGps(int count, {double stepLat = 0.00003}) => [
      for (var i = 0; i < count; i++)
        Position(
          latitude: 10.7769 + i * stepLat,
          longitude: 106.7009,
          timestamp: t0.add(Duration(seconds: i)),
          accuracy: 5.0,
          altitude: 10.0,
          altitudeAccuracy: 1.0,
          heading: 0.0,
          headingAccuracy: 1.0,
          speed: 3.0,
          speedAccuracy: 0.2,
        ),
    ];

    test(
      'recorded_gps_distance uses fresh terminal kcal instead of stale state.caloriesBurned across Walking, Running, Cycling',
      () {
        final profile = _makeProfile(weightKg: 75.0);
        for (final (activity, distanceM, movingSec) in [
          ('Walking', 1500.0, 1000),
          ('Running', 5000.0, 1500),
          ('Cycling', 10000.0, 1800),
        ]) {
          final expectedFreshKcal = WorkoutMetricsCalculator.computeCaloriesKcal(
            profile: profile,
            activityType: activity,
            distanceMeters: distanceM,
            durationSec: movingSec,
            movingDurationSec: movingSec,
          );
          final staleKcal = expectedFreshKcal - 15;
          expect(staleKcal, greaterThan(0));

          final state = WorkoutSessionState(
            status: RecordingState.stopping,
            activityType: activity,
            trackingMode: 'outdoor',
            recordingSource: 'gps',
            startedAt: t0,
            durationSeconds: movingSec,
            movingTimeSeconds: movingSec,
            distanceMeters: distanceM,
            gpsDistanceMeters: distanceM,
            caloriesBurned: staleKcal,
          );

          final result = finalizer.finalize(
            state: state,
            userId: 'user-test',
            finishedAt: t0.add(Duration(seconds: movingSec)),
            caloriesBurned: expectedFreshKcal,
            fallbackStrideLengthMeters: 0.75,
            trackingEngine: engine,
            rawGpsPositions: makeRawGps(5),
            filteredRouteSegments: const [
              [LatLng(10.7769, 106.7009), LatLng(10.7780, 106.7009)],
            ],
            userProfile: profile,
          );

          expect(
            result.caloriesBurned,
            equals(expectedFreshKcal),
            reason:
                '$activity must persist fresh terminal kcal, not stale state.caloriesBurned',
          );
          expect(
            result.session.caloriesKcal,
            equals(expectedFreshKcal.toDouble()),
          );

          final audit =
              jsonDecode(result.session.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final resolution = extractMeasurementCoverage(
            audit,
            storedDurationSec: result.session.durationSec,
            storedMovingTimeSec: result.session.movingTimeSec,
          );
          expect(resolution.isLegacyAbsent, isTrue);
          expect(
            resolution.legacyView!.coverageCompleteness,
            CoverageCompleteness.legacyUnspecified,
          );
          expect(resolution.legacyView!.storedDurationSec, movingSec);
          expect(resolution.legacyView!.storedMovingTimeSec, movingSec);

          final claim = WorkoutRemoteDataSource.buildResearchResult(
            result.session,
          )!;
          expect(extractMeasurementCoverage(claim).isLegacyAbsent, isTrue);
          expect(claim['calories_kcal'], expectedFreshKcal);
        }
      },
    );

    test(
      'recorded_gps_distance preserves 0 kcal when distance <= 0 or movingTimeSec <= 0 even with stale state.caloriesBurned',
      () {
        final profile = _makeProfile(weightKg: 70.0);
        final zeroMovingState = WorkoutSessionState(
          status: RecordingState.stopping,
          activityType: 'Walking',
          trackingMode: 'outdoor',
          recordingSource: 'gps',
          startedAt: t0,
          durationSeconds: 120,
          movingTimeSeconds: 0,
          distanceMeters: 50.0,
          gpsDistanceMeters: 50.0,
          caloriesBurned: 12,
        );

        final resZeroMoving = finalizer.finalize(
          state: zeroMovingState,
          userId: 'user-test',
          finishedAt: t0.add(const Duration(seconds: 120)),
          caloriesBurned: 0,
          fallbackStrideLengthMeters: 0.75,
          trackingEngine: engine,
          rawGpsPositions: makeRawGps(3),
          filteredRouteSegments: const [],
          userProfile: profile,
        );
        expect(resZeroMoving.caloriesBurned, equals(0));
        expect(resZeroMoving.session.caloriesKcal, equals(0.0));

        final audit =
            jsonDecode(resZeroMoving.session.routeMatchMetricsJson)
                as Map<String, dynamic>;
        final cov = extractMeasurementCoverage(
          audit,
          storedDurationSec: resZeroMoving.session.durationSec,
          storedMovingTimeSec: resZeroMoving.session.movingTimeSec,
        );
        expect(cov.isLegacyAbsent, isTrue);
        expect(cov.legacyView!.storedDurationSec, 120);
        expect(cov.legacyView!.storedMovingTimeSec, 0);
        expect(
          cov.legacyView!.metricAvailability.calories,
          MetricAvailabilityStatus.legacyUnspecified,
        );
      },
    );

    testWidgets(
      'Record uses profile mass for Compendium kcal and reports absence across modes',
      (tester) async {
        const liveActivityChannel = MethodChannel('aetron/live_activity');
        final messages = <MethodCall>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(liveActivityChannel, (call) async {
          messages.add(call);
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(liveActivityChannel, null),
        );
        for (final (mode, speedMs) in [
          ('Walking', 1.5),
          ('Running', 1.8),
          ('Cycling', 6.0),
        ]) {
          for (final (weightKg, owner) in [
            (double.nan, null),
            (60.0, null),
            (82.5, 'prior-account'),
          ]) {
            messages.clear();
            final h = _RecordHarness(tester, simulateIosLiveActivity: true);
            final hasWeight = owner == null && weightKg.isFinite;
            final label = '$mode, profile weight $weightKg, owner $owner';
            try {
              h.profileOwner = owner;
              h.notifier.setUserProfile(weightKg: weightKg, heightCm: 180);
              h.profileOwner = null;
              h.container.invalidate(currentUserIdProvider);
              await h.start(mode);
              await h.pumpMs(50);
              h.locations.emit(h.gpsAt(northMeters: 0, speed: speedMs));
              await h.pumpMs(450);
              h.locations.emit(
                h.gpsAt(northMeters: 0.5 * speedMs, speed: speedMs),
              );
              await h.pumpMs(500);
              for (var second = 2; second <= 10; second++) {
                h.locations.emit(
                  h.gpsAt(northMeters: second * speedMs, speed: speedMs),
                );
                await h.pumpMs(1000);
              }
              expect(h.state.distanceMeters, greaterThan(0), reason: label);
              if (!hasWeight) {
                expect(h.state.liveCaloriesAvailable, isFalse, reason: label);
                expect(h.state.caloriesBurned, 0, reason: label);
              }
              await h.stop();
              final session = h.repository.saved.last;
              final terminalMessage = messages.lastWhere(
                (m) => m.method == 'endWorkout',
              );
              expect(
                terminalMessage.arguments['caloriesBurned'],
                hasWeight ? session.caloriesKcal.toInt() : null,
                reason: label,
              );
              if (!hasWeight) {
                final liveMessages = messages.where(
                  (m) => m.method == 'syncWorkout',
                );
                expect(liveMessages, isNotEmpty, reason: label);
                for (final message in liveMessages) {
                  expect(message.arguments['caloriesBurned'], isNull, reason: label);
                }
              }
              final audit =
                  jsonDecode(session.routeMatchMetricsJson)
                      as Map<String, dynamic>;
              final coverage = extractMeasurementCoverage(audit);
              expect(
                coverage.isValid,
                isTrue,
                reason: '$label: ${coverage.errors}',
              );
              final result = coverage.coverage!;
              final claim = WorkoutRemoteDataSource.buildResearchResult(
                session,
              )!;
              final uploaded = extractMeasurementCoverage(claim);
              expect(uploaded.isValid, isTrue, reason: label);
              expect(uploaded.coverage!.weightKgUsed, result.weightKgUsed);
              expect(
                uploaded.coverage!.metricAvailability.calories,
                result.metricAvailability.calories,
              );
              expect(
                result.weightKgUsed,
                hasWeight ? weightKg : null,
                reason: label,
              );
              expect(
                result.weightProvenance,
                hasWeight
                    ? WeightProvenance.userProfile
                    : WeightProvenance.unavailable,
                reason: label,
              );
              expect(
                result.distanceTimeAlignment,
                DistanceTimeAlignment.alignedGpsEdges,
                reason: label,
              );
              if (hasWeight) {
                expect(
                  result.energyBasis,
                  EnergyBasis.grossCompendium2024_1kcalPerKgH,
                  reason: label,
                );
                if (mode == 'Running') {
                  expect(result.metCodeUsed, '12029');
                  expect(
                    result.sourceGeneration,
                    'compendium_2024_running_speed_range',
                  );
                }
                expect(
                  result.metricAvailability.calories,
                  MetricAvailabilityStatus.partialEstimate,
                  reason: label,
                );
                expect(result.metValueUsed, greaterThan(0), reason: label);
              } else {
                expect(
                  result.energyBasis,
                  EnergyBasis.unavailable,
                  reason: label,
                );
                expect(
                  result.metricAvailability.calories,
                  MetricAvailabilityStatus.unavailable,
                  reason: label,
                );
                expect(session.caloriesKcal, 0, reason: label);
              }
            } finally {
              await h.dispose();
            }
          }
        }
      },
    );
  });

  group('Slice 3 — P6-M3 & T15-TIME-TAXONOMY / T15-MODE-MATRIX', () {
    testWidgets(
      'continuous GPS motion emits valid coverage_version: 1 across Walking, Running, Cycling (Cycling strictly zero steps)',
      (tester) async {
        for (final (mode, speedMs) in [
          ('Walking', 1.4),
          ('Running', 3.0),
          ('Cycling', 6.0),
        ]) {
          final h = _RecordHarness(tester);
          try {
            h.notifier.setUserProfile(weightKg: 70.0, heightCm: 175.0);
            await h.start(mode);
            await h.pumpMs(50);
            h.locations.emit(h.gpsAt(northMeters: 0, speed: speedMs));
            await h.pumpMs(450);
            h.locations.emit(h.gpsAt(northMeters: speedMs * 0.5, speed: speedMs));
            await h.pumpMs(500);
            if (mode == 'Cycling') {
              h.steps.emit(
                WorkoutStepUpdate(
                  totalSessionSteps: 40,
                  activeSessionSteps: 40,
                  deltaSteps: 40,
                  currentCadenceSpm: 110,
                  avgCadenceSpm: 110,
                  timestamp: h.now(),
                  isPaused: false,
                  source: StepSensorSource.forestOak,
                  isCadenceAvailable: true,
                ),
              );
            }
            for (var s = 2; s <= 10; s++) {
              h.locations.emit(
                h.gpsAt(northMeters: s * speedMs, speed: speedMs),
              );
              await h.pumpMs(1000);
            }
            await h.stop();

            final session = h.repository.saved.last;
            final audit =
                jsonDecode(session.routeMatchMetricsJson)
                    as Map<String, dynamic>;
            final resolution = extractMeasurementCoverage(audit);
            expect(
              resolution.isValid,
              isTrue,
              reason: '$mode coverage invalid: ${resolution.errors}',
            );
            final cov = resolution.coverage!;
            expect(cov.coverageVersion, equals(1));
            expect(
              cov.supportedMovingMs +
                  cov.confirmedStationaryMs +
                  cov.unknownActiveMs,
              equals(cov.elapsedActiveMs),
            );
            expect(cov.elapsedActiveMs, equals(10000));
            expect(cov.manualPausedMs, equals(0));
            // The first admitted seed is at 50 ms and the final input
            // capture at 9,000 ms. The start and silence at stop lack support.
            expect(cov.supportedMovingMs, equals(8950), reason: mode);
            expect(cov.unknownActiveMs, equals(1050), reason: mode);
            expect(
              cov.coverageCompleteness,
              equals(CoverageCompleteness.partial),
            );
            expect(cov.movingAvailability, equals(MovingAvailability.partial));
            expect(
              cov.movingSupportSources,
              equals([MovingSupportSource.gpsAcceptedEdgeTicks]),
            );
            expect(
              cov.distanceTimeAlignment,
              equals(DistanceTimeAlignment.alignedGpsEdges),
            );

            if (mode == 'Cycling') {
              expect(session.steps, equals(0));
              expect(h.state.stepDistanceMeters, equals(0.0));
              expect(
                cov.metricAvailability.cadence,
                equals(MetricAvailabilityStatus.notApplicable),
              );
            }
          } finally {
            await h.dispose();
          }
        }
      },
    );

    testWidgets(
      'GPS motion + manual pause + resume tracks manual_paused_ms strictly outside elapsed_active_ms',
      (tester) async {
        final h = _RecordHarness(tester);
        try {
          h.notifier.setUserProfile(weightKg: 70.0);
          await h.start('Running');
          await h.pumpMs(50);
          h.locations.emit(h.gpsAt(northMeters: 0, speed: 3.0));
          await h.pumpMs(450);
          h.locations.emit(h.gpsAt(northMeters: 1.5, speed: 3.0));
          await h.pumpMs(500);
          for (var s = 2; s <= 5; s++) {
            h.locations.emit(h.gpsAt(northMeters: s * 3.0, speed: 3.0));
            await h.pumpMs(1000);
          }

          await h.pause();
          await h.pumpMs(15000);
          await h.resume();

          h.locations.emit(h.gpsAt(northMeters: 200.0, speed: 3.0));
          await h.pumpMs(450);
          h.locations.emit(h.gpsAt(northMeters: 201.5, speed: 3.0));
          await h.pumpMs(550);
          for (var s = 2; s <= 5; s++) {
            h.locations.emit(h.gpsAt(northMeters: 200.0 + s * 3.0, speed: 3.0));
            await h.pumpMs(1000);
          }
          await h.stop();

          final session = h.repository.saved.last;
          final audit =
              jsonDecode(session.routeMatchMetricsJson) as Map<String, dynamic>;
          final res = extractMeasurementCoverage(audit);
          expect(res.isValid, isTrue, reason: '${res.errors}');
          final cov = res.coverage!;
          expect(cov.elapsedActiveMs, equals(10000));
          expect(cov.manualPausedMs, equals(15000));
          expect(
            cov.supportedMovingMs +
                cov.confirmedStationaryMs +
                cov.unknownActiveMs,
            equals(cov.elapsedActiveMs),
          );
          expect(session.durationSec, equals(10));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'confirmed GPS stationary credits confirmed_stationary_ms ONLY with corroborated sensor policy; missing speedAccuracy stays unknown',
      (tester) async {
        final hStat = _RecordHarness(tester);
        try {
          await hStat.start('Walking');
          hStat.locations.emit(
            hStat.gpsAt(northMeters: 0, speed: 0.0, speedAccuracy: 0.2),
          );
          for (var s = 1; s <= 10; s++) {
            await hStat.pumpMs(1000);
            hStat.locations.emit(
              hStat.gpsAt(northMeters: 0, speed: 0.0, speedAccuracy: 0.2),
            );
          }
          await hStat.stop();

          final statAudit =
              jsonDecode(hStat.repository.saved.last.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final statRes = extractMeasurementCoverage(statAudit);
          expect(statRes.isValid, isTrue, reason: '${statRes.errors}');
          final statCov = statRes.coverage!;
          expect(statCov.elapsedActiveMs, equals(10000));
          expect(statCov.supportedMovingMs, equals(0));
          expect(statCov.confirmedStationaryMs, equals(10000));
          expect(statCov.unknownActiveMs, equals(0));
          expect(
            statCov.stationaryEvidenceBasis,
            equals(StationaryEvidenceBasis.gpsStationarySensorPolicy),
          );
          expect(
            statCov.coverageCompleteness,
            equals(CoverageCompleteness.confirmedZero),
          );
          expect(
            statCov.movingAvailability,
            equals(MovingAvailability.confirmedZero),
          );
        } finally {
          await hStat.dispose();
        }

        final hUncorr = _RecordHarness(tester);
        try {
          await hUncorr.start('Walking');
          hUncorr.locations.emit(
            hUncorr.gpsAt(northMeters: 0, speed: 0.0, speedAccuracy: 0.0),
          );
          for (var s = 1; s <= 10; s++) {
            await hUncorr.pumpMs(1000);
            hUncorr.locations.emit(
              hUncorr.gpsAt(northMeters: 0, speed: 0.0, speedAccuracy: 0.0),
            );
          }
          await hUncorr.stop();

          final uncorrAudit =
              jsonDecode(hUncorr.repository.saved.last.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final uncorrRes = extractMeasurementCoverage(uncorrAudit);
          expect(uncorrRes.isValid, isTrue, reason: '${uncorrRes.errors}');
          final uncorrCov = uncorrRes.coverage!;
          expect(uncorrCov.confirmedStationaryMs, equals(0));
          expect(uncorrCov.unknownActiveMs, equals(10000));
          expect(
            uncorrCov.stationaryEvidenceBasis,
            equals(StationaryEvidenceBasis.none),
          );
          expect(
            uncorrCov.coverageCompleteness,
            equals(CoverageCompleteness.unavailable),
          );
        } finally {
          await hUncorr.dispose();
        }
      },
    );

    testWidgets(
      'GPS outage (> 5 s raw silence) maps to unknown_active_ms, NEVER confirmed_stationary_ms',
      (tester) async {
        final h = _RecordHarness(tester);
        try {
          await h.start('Running');
          h.locations.emit(h.gpsAt(northMeters: 0, speed: 3.0));
          await h.pumpMs(500);
          h.locations.emit(h.gpsAt(northMeters: 1.5, speed: 3.0));
          await h.pumpMs(500);
          for (var s = 2; s <= 5; s++) {
            h.locations.emit(h.gpsAt(northMeters: s * 3.0, speed: 3.0));
            await h.pumpMs(1000);
          }
          await h.pumpMs(15000);
          await h.stop();

          final audit =
              jsonDecode(h.repository.saved.last.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final res = extractMeasurementCoverage(audit);
          expect(res.isValid, isTrue, reason: '${res.errors}');
          final cov = res.coverage!;
          expect(cov.elapsedActiveMs, equals(20000));
          expect(cov.confirmedStationaryMs, equals(0));
          expect(
            cov.stationaryEvidenceBasis,
            equals(StationaryEvidenceBasis.none),
          );
          expect(cov.unknownActiveMs, greaterThanOrEqualTo(9000));
          expect(cov.coverageCompleteness, equals(CoverageCompleteness.partial));
          expect(cov.movingAvailability, equals(MovingAvailability.partial));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'Oak step fallback: complete, partial, aggregate-only (unavailable), and wall-clock reversal (1900 ms preserved)',
      (tester) async {
        // 1. Aggregate-only (zero motionIntervals) -> unavailable
        final hAgg = _RecordHarness(tester, failGpsStartup: true);
        try {
          await hAgg.start('Walking');
          await hAgg.pumpMs(1000);
          hAgg.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 10,
              activeSessionSteps: 10,
              deltaSteps: 10,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: hAgg.now(),
              capturedAt: hAgg.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
            ),
          );
          await hAgg.pumpMs(3000);
          await hAgg.stop();
          final aggSession = hAgg.repository.saved.last;
          final aggAudit =
              jsonDecode(aggSession.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final aggRes = extractMeasurementCoverage(aggAudit);
          expect(aggRes.isValid, isTrue, reason: '${aggRes.errors}');
          expect(aggRes.coverage!.elapsedActiveMs, equals(4000));
          expect(aggRes.coverage!.supportedMovingMs, equals(0));
          expect(aggRes.coverage!.confirmedStationaryMs, equals(0));
          expect(aggRes.coverage!.unknownActiveMs, equals(4000));
          expect(
            aggRes.coverage!.coverageCompleteness,
            equals(CoverageCompleteness.unavailable),
          );
          expect(
            aggRes.coverage!.movingAvailability,
            equals(MovingAvailability.unavailable),
          );
          expect(
            aggRes.coverage!.metricAvailability.calories,
            equals(MetricAvailabilityStatus.unavailable),
          );
          expect(aggSession.caloriesKcal, equals(0.0));
        } finally {
          await hAgg.dispose();
        }

        // 2. Complete Oak positive support covering full active duration
        final hComplete = _RecordHarness(tester, failGpsStartup: true);
        try {
          await hComplete.start('Walking');
          await hComplete.pumpMs(2000);
          final tc0 = hComplete.origin;
          hComplete.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 6,
              activeSessionSteps: 6,
              deltaSteps: 6,
              currentCadenceSpm: 110,
              avgCadenceSpm: 110,
              timestamp: hComplete.now(),
              capturedAt: tc0.add(const Duration(seconds: 2)),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: true,
              motionIntervals: [
                (start: tc0, end: tc0.add(const Duration(seconds: 2))),
              ],
            ),
          );
          await hComplete.stop();
          final compAudit =
              jsonDecode(hComplete.repository.saved.last.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final compRes = extractMeasurementCoverage(compAudit);
          expect(compRes.isValid, isTrue, reason: '${compRes.errors}');
          expect(compRes.coverage!.elapsedActiveMs, equals(2000));
          expect(compRes.coverage!.supportedMovingMs, equals(2000));
          expect(compRes.coverage!.unknownActiveMs, equals(0));
          expect(
            compRes.coverage!.coverageCompleteness,
            equals(CoverageCompleteness.completePositive),
          );
          expect(
            compRes.coverage!.movingSupportSources,
            equals([MovingSupportSource.oakEstimatedPositiveIntervals]),
          );
        } finally {
          await hComplete.dispose();
        }

        // 3. Wall-clock reversal (1900 ms preserved in supported_moving_ms, wall_clock_reversal_observed: true)
        final hRev = _RecordHarness(tester, failGpsStartup: true);
        try {
          await hRev.start('Walking');
          await hRev.pumpMs(2000);
          final t0 = hRev.origin;
          hRev.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 4,
              activeSessionSteps: 4,
              deltaSteps: 4,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: hRev.now(),
              capturedAt: t0.add(const Duration(milliseconds: 1900)),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
              motionIntervals: [
                (start: t0, end: t0.add(const Duration(milliseconds: 1900))),
              ],
            ),
          );
          await hRev.pumpMs(500);
          hRev.wallOffsetMs = -2000;
          await hRev.pumpMs(500);
          hRev.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 6,
              activeSessionSteps: 6,
              deltaSteps: 2,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: hRev.now(),
              capturedAt: t0.add(const Duration(milliseconds: 2900)),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
              motionIntervals: [
                (
                  start: t0.add(const Duration(milliseconds: 1900)),
                  end: t0.add(const Duration(milliseconds: 2900)),
                ),
              ],
            ),
          );
          await hRev.pumpMs(800);
          hRev.wallOffsetMs = 0;
          await hRev.pumpMs(1200);
          await hRev.stop();

          final revSession = hRev.repository.saved.last;
          final revAudit =
              jsonDecode(revSession.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          final revRes = extractMeasurementCoverage(revAudit);
          expect(revRes.isValid, isTrue, reason: '${revRes.errors}');
          final revCov = revRes.coverage!;
          expect(revCov.elapsedActiveMs, equals(5000));
          expect(revCov.supportedMovingMs, equals(1900));
          expect(revCov.supportedMovingExactSec, closeTo(1.9, 1e-9));
          expect(revCov.confirmedStationaryMs, equals(0));
          expect(revCov.unknownActiveMs, equals(3100));
          expect(revCov.clockBasis.wallClockReversalObserved, isTrue);
          expect(
            revCov.clockBasis.captureClockMapping,
            equals(CaptureClockMapping.wallReversalObserved),
          );
          expect(
            revCov.movingSupportSources,
            equals([MovingSupportSource.oakEstimatedPositiveIntervals]),
          );
          expect(revCov.coverageCompleteness, equals(CoverageCompleteness.partial));
          expect(revCov.movingAvailability, equals(MovingAvailability.partial));
          expect(revSession.movingTimeSec, equals(1));
        } finally {
          await hRev.dispose();
        }
      },
    );

    testWidgets('zero active elapsed emits valid empty coverage', (tester) async {
      final h = _RecordHarness(tester);
      try {
        await h.start('Cycling');
        await h.stop();

        final session = h.repository.saved.last;
        final audit =
            jsonDecode(session.routeMatchMetricsJson) as Map<String, dynamic>;
        final res = extractMeasurementCoverage(audit);
        expect(res.isValid, isTrue, reason: '${res.errors}');
        final cov = res.coverage!;
        expect(cov.elapsedActiveMs, equals(0));
        expect(cov.supportedMovingMs, equals(0));
        expect(cov.confirmedStationaryMs, equals(0));
        expect(cov.unknownActiveMs, equals(0));
        expect(cov.coverageCompleteness, equals(CoverageCompleteness.empty));
        expect(cov.movingAvailability, equals(MovingAvailability.empty));
      } finally {
        await h.dispose();
      }
    });
  });

  group('Slice 4 — P6-M4 & T15-LAPS-CONSERVATION', () {
    testWidgets(
      'multi-km jump does NOT fabricate 1s minimums and conserves distance & duration exactly',
      (tester) async {
        final h = _RecordHarness(tester, failGpsStartup: true);
        try {
          await h.start('Walking');
          await h.pumpMs(10000);
          h.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 3500,
              activeSessionSteps: 3500,
              deltaSteps: 3500,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: h.now(),
              capturedAt: h.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
            ),
          );
          await h.stop();

          final session = h.repository.saved.last;
          final audit =
              jsonDecode(session.routeMatchMetricsJson) as Map<String, dynamic>;
          final totalLapDur = session.lapSplits.fold<int>(
            0,
            (sum, lap) => sum + lap.durationSeconds,
          );
          final totalLapDist = session.lapSplits.fold<double>(
            0.0,
            (sum, lap) => sum + lap.distanceKm,
          );
          final unallocDist =
              (audit['unallocated_lap_distance_km'] as num?)?.toDouble();
          final unallocDur = audit['unallocated_lap_duration_sec'] as int?;

          expect(
            totalLapDur,
            lessThanOrEqualTo(session.durationSec),
            reason:
                'Must NEVER fabricate 1s minimums causing sum(lap.duration) > durationSec',
          );
          expect(unallocDist, isNotNull);
          expect(unallocDur, isNotNull);
          expect(totalLapDist + unallocDist!, closeTo(session.distanceKm, 1e-9));
          expect(totalLapDur + unallocDur!, equals(session.durationSec));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'trailing positive remainder (< 1 km) is closed at stopWorkout with exact distance & duration conservation',
      (tester) async {
        final h = _RecordHarness(tester);
        try {
          await h.start('Cycling');
          h.locations.emit(h.gpsAt(northMeters: 0, speed: 10.0));
          for (var s = 1; s <= 235; s++) {
            await h.pumpMs(1000);
            h.locations.emit(h.gpsAt(northMeters: s * 10.0, speed: 10.0));
          }
          await h.stop();

          final session = h.repository.saved.last;
          final audit =
              jsonDecode(session.routeMatchMetricsJson) as Map<String, dynamic>;

          expect(session.lapSplits.length, equals(3));
          expect(session.lapSplits[0].index, equals(1));
          expect(session.lapSplits[0].distanceKm, closeTo(1.0, 1e-9));
          expect(session.lapSplits[1].index, equals(2));
          expect(session.lapSplits[1].distanceKm, closeTo(1.0, 1e-9));
          expect(session.lapSplits[2].index, equals(3));
          expect(session.lapSplits[2].distanceKm, greaterThan(0.3));
          expect(session.lapSplits[2].distanceKm, lessThan(0.4));

          final totalLapDist = session.lapSplits.fold<double>(
            0.0,
            (sum, lap) => sum + lap.distanceKm,
          );
          final totalLapDur = session.lapSplits.fold<int>(
            0,
            (sum, lap) => sum + lap.durationSeconds,
          );
          final unallocDist =
              (audit['unallocated_lap_distance_km'] as num).toDouble();
          final unallocDur = audit['unallocated_lap_duration_sec'] as int;

          expect(totalLapDist + unallocDist, closeTo(session.distanceKm, 1e-9));
          expect(totalLapDur + unallocDur, equals(session.durationSec));
          expect(unallocDist, closeTo(0.0, 1e-9));
          expect(unallocDur, equals(0));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'exact 1.000 km boundary emits no duplicate zero-length lap and accounts trailing idle duration explicitly',
      (tester) async {
        final h = _RecordHarness(tester);
        try {
          await h.start('Running');
          h.locations.emit(h.gpsAt(northMeters: 0, speed: 4.0));
          var lastNorth = 0.0;
          for (var s = 1; s <= 260 && h.state.distanceMeters < 1000.0; s++) {
            await h.pumpMs(1000);
            lastNorth = s * 4.0;
            h.locations.emit(h.gpsAt(northMeters: lastNorth, speed: 4.0));
          }
          expect(h.state.distanceMeters, greaterThanOrEqualTo(1000.0));
          for (var i = 1; i <= 30; i++) {
            await h.pumpMs(1000);
            h.locations.emit(
              h.gpsAt(northMeters: lastNorth, speed: 0.0, speedAccuracy: 0.2),
            );
          }
          await h.stop();

          final session = h.repository.saved.last;
          final audit =
              jsonDecode(session.routeMatchMetricsJson) as Map<String, dynamic>;
          for (final lap in session.lapSplits) {
            expect(lap.distanceKm, greaterThan(0.0));
            expect(lap.durationSeconds, greaterThan(0));
          }
          final totalLapDist = session.lapSplits.fold<double>(
            0.0,
            (sum, lap) => sum + lap.distanceKm,
          );
          final totalLapDur = session.lapSplits.fold<int>(
            0,
            (sum, lap) => sum + lap.durationSeconds,
          );
          final unallocDist =
              (audit['unallocated_lap_distance_km'] as num).toDouble();
          final unallocDur = audit['unallocated_lap_duration_sec'] as int;

          expect(totalLapDist + unallocDist, closeTo(session.distanceKm, 1e-9));
          expect(totalLapDur + unallocDur, equals(session.durationSec));
        } finally {
          await h.dispose();
        }
      },
    );

    testWidgets(
      'zero-duration lap crossing emits no fabricated 1s lap and conserves exact active duration',
      (tester) async {
        final hZero = _RecordHarness(tester, failGpsStartup: true);
        try {
          await hZero.start('Walking');
          hZero.steps.emit(
            WorkoutStepUpdate(
              totalSessionSteps: 2000,
              activeSessionSteps: 2000,
              deltaSteps: 2000,
              currentCadenceSpm: 0,
              avgCadenceSpm: 0,
              timestamp: hZero.now(),
              capturedAt: hZero.now(),
              isPaused: false,
              source: StepSensorSource.forestOak,
              isCadenceAvailable: false,
            ),
          );
          await hZero.stop();
          final zeroSession = hZero.repository.saved.last;
          final zeroAudit =
              jsonDecode(zeroSession.routeMatchMetricsJson)
                  as Map<String, dynamic>;
          expect(zeroSession.durationSec, equals(0));
          expect(zeroSession.lapSplits, isEmpty);
          expect(
            (zeroAudit['unallocated_lap_distance_km'] as num).toDouble(),
            closeTo(zeroSession.distanceKm, 1e-9),
          );
          expect(zeroAudit['unallocated_lap_duration_sec'], equals(0));
        } finally {
          await hZero.dispose();
        }
      },
    );
  });
}
