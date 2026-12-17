import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/utils/workout_telemetry_resolver.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_metric_tile.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class _Acquisition extends IodSensorAcquisitionService {
  int observedSteps = 0;
  @override
  void addStepDelta(int delta) {
    observedSteps += delta;
    super.addStepDelta(delta);
  }

  final events = StreamController<MotionSensorObservation>.broadcast();
  @override
  Stream<MotionSensorObservation> get motionStream => events.stream;
  @override
  void start() {}
  @override
  void stop() {}
  @override
  void dispose() {
    unawaited(events.close());
    super.dispose();
  }
}

class _Steps implements StepTrackingService {
  final events = StreamController<WorkoutStepUpdate>.broadcast();
  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;
  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}
  @override
  Future<void>? flushPendingWalkingSteps() => null;
  @override
  void pauseTracking([DateTime? timestamp]) {}
  @override
  void resumeTracking([DateTime? timestamp]) {}
  @override
  void stopTracking() {}
  @override
  bool get isCadenceAvailable => true;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Gps implements LocationTrackingService {
  final events = StreamController<Position>.broadcast();
  @override
  Stream<Position> get positionStream => events.stream;
  @override
  Future<void> startTracking(String activityType) async {}
  @override
  Future<Position?> getLastKnownPosition() async => null;
  @override
  void stopTracking() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Repo implements WorkoutRepository {
  WorkoutSession? saved;
  @override
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  }) async {
    saved = session;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Coordinator implements WorkoutRecordingCoordinator {
  @override
  void bufferRawGpsPoint(
    Position position, {
    required String? workoutId,
    String deviceSource = 'geolocator_position_stream',
    DateTime? receivedAt,
  }) {}
  @override
  void queueLiveRouteSnapshot({
    required String? workoutId,
    required List<List<LatLng>> routeSegments,
    required double lastGpsGapDurationSec,
    required bool isGpsSignalWeak,
  }) {}

  @override
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {};

  int rawSteps = 0;
  @override
  void bufferRawStepInterval(
    int stepsCount, {
    required DateTime? startedAt,
    required String? workoutId,
    DateTime? observationTime,
    String deviceSource = 'pedometer_step_count_stream',
  }) {
    rawSteps += stepsCount;
  }

  @override
  Future<void> createRemoteWorkoutShell({
    required String? sessionId,
    required DateTime? startedAt,
    required String activityType,
    required String mode,
  }) async {}
  @override
  Future<void> drainLocalWrites() async {}
  @override
  void dispose() {}
  @override
  void reset() {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Watch extends Fake implements Stopwatch {
  _Watch(this.now);
  final int Function() now;
  int accumulated = 0;
  int? started;
  @override
  void start() {
    started ??= now();
  }

  @override
  void stop() {
    if (started != null) accumulated += now() - started!;
    started = null;
  }

  @override
  void reset() {
    accumulated = 0;
    if (started != null) started = now();
  }

  @override
  Duration get elapsed => Duration(
    microseconds: accumulated + (started == null ? 0 : now() - started!),
  );
  @override
  bool get isRunning => started != null;
  @override
  int get elapsedMicroseconds => elapsed.inMicroseconds;
  @override
  int get elapsedMilliseconds => elapsed.inMilliseconds;
}

class _Credit implements RecordGpsCreditPort {
  bool rejectNext = false;
  int refusedPositiveEdges = 0;
  @override
  RecordGpsCreditResult credit({
    required RecordGpsCreditRequest request,
    required AdaptiveDistanceLedger? ledger,
  }) {
    if (rejectNext) {
      rejectNext = false;
      ledger!.rejectThrough(
        request.position.timestamp
            .difference(request.startedAt!)
            .inMicroseconds,
        offered: DistanceSource.gps,
      );
    }
    final result = const DefaultRecordGpsCredit().credit(
      request: request,
      ledger: ledger,
    );
    if (request.proposedMeters > 0 && result.distanceMeters == 0) {
      refusedPositiveEdges++;
    }
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const archive = String.fromEnvironment(
    'USER1_FIELD_ARCHIVE',
    defaultValue: '',
  );
  if (archive.isEmpty) {
    test(
      'private user1 field replay requires USER1_FIELD_ARCHIVE',
      () {},
      skip:
          'Pass --dart-define=USER1_FIELD_ARCHIVE=<private archive directory>',
    );
    return;
  }
  const output = String.fromEnvironment('USER1_REPLAY_OUTPUT');
  final sessions =
      jsonDecode(
            File('$archive/user1_workout_sessions.json').readAsStringSync(),
          )
          as List;
  for (final mode in ['aligned', 'skew', 'rejected-edge']) {
    final clockSkew = mode == 'skew';
    for (var sessionIndex = 0; sessionIndex < 2; sessionIndex++) {
      testWidgets(
        'user1 cycling field replay #$sessionIndex mode=$mode retains admitted movement',
        (tester) async {
          final session = sessions[sessionIndex] as Map<String, dynamic>;
          final rows =
              jsonDecode(
                    File(
                      '$archive/raw_gps_${sessionIndex}_${session['id']}.json',
                    ).readAsStringSync(),
                  )
                  as List;
          final origin = DateTime.parse(session['started_at'] as String);
          var nowUs = 0;
          final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
          final repo = _Repo(), raw = _Coordinator();
          final credit = _Credit();
          final container = ProviderContainer(
            overrides: [
              currentUserIdProvider.overrideWith((_) => null),
              recordGpsCreditProvider.overrideWithValue(credit),
              workoutRecordingClockProvider.overrideWithValue((
                // Exercise independent platform clocks with sub-millisecond skew.
                now: () => origin.add(Duration(microseconds: nowUs++)),
                stopwatch: () => _Watch(
                  () => nowUs + (clockSkew && nowUs >= 11000000 ? 1000 : 0),
                ),
              )),
              iodAcquisitionServiceProvider.overrideWithValue(acquisition),
              stepTrackingServiceProvider.overrideWithValue(steps),
              locationTrackingServiceProvider.overrideWithValue(gps),
              workoutRepositoryProvider.overrideWithValue(repo),
              workoutRecordingCoordinatorProvider.overrideWithValue(raw),
            ],
          );
          final listener = container.listen(workoutSessionProvider, (_, _) {});
          final notifier = container.read(workoutSessionProvider.notifier);
          Position position(dynamic row) => Position(
            latitude: (row['latitude'] as num).toDouble(),
            longitude: (row['longitude'] as num).toDouble(),
            timestamp: DateTime.parse(row['timestamp'] as String),
            accuracy: (row['accuracy'] as num).toDouble(),
            altitude: (row['altitude'] as num).toDouble(),
            altitudeAccuracy: (row['altitude_accuracy'] as num).toDouble(),
            heading: (row['heading'] as num).toDouble(),
            headingAccuracy: (row['heading_accuracy'] as num).toDouble(),
            speed: (row['speed'] as num).toDouble(),
            speedAccuracy: (row['speed_accuracy'] as num).toDouble(),
          );
          notifier.setUserProfile(heightCm: 170, weightKg: 74, gender: 'male');
          notifier.startWorkout(
            'Cycling',
            startupGpsLock: position(rows.first),
          );
          await tester.pump();
          Future<void> settle(Future<void> operation) async {
            var done = false;
            final pending = operation.then((_) => done = true);
            for (var i = 0; i < 50 && !done; i++) {
              await tester.runAsync(() => Future<void>.delayed(Duration.zero));
              await tester.pump();
            }
            expect(done, true);
            await pending;
          }

          var simulatedUs = 0;
          var nextTickUs = 1000000;
          Future<void> advanceTo(int targetUs) async {
            while (nextTickUs <= targetUs) {
              nowUs = nextTickUs;
              await tester.pump(
                Duration(microseconds: nextTickUs - simulatedUs),
              );
              simulatedUs = nextTickUs;
              nextTickUs += 1000000;
            }
            nowUs = targetUs;
            await tester.pump(Duration(microseconds: targetUs - simulatedUs));
            simulatedUs = targetUs;
          }

          var positiveSpeedSamples = 0;
          double? refusedLiveSpeed;
          var maxLiveSpeed = 0.0;
          var lastLiveSpeed = 0.0;
          for (final row in rows.skip(1)) {
            await advanceTo(
              DateTime.parse(
                row['received_at'] as String,
              ).difference(origin).inMicroseconds,
            );
            if (mode == 'rejected-edge' && identical(row, rows[20])) {
              credit.rejectNext = true;
            }
            gps.events.add(position(row));
            await tester.pump();
            final live = container.read(workoutSessionProvider);
            lastLiveSpeed = live.speedKmh;
            if (mode == 'rejected-edge' && identical(row, rows[20])) {
              refusedLiveSpeed = live.speedKmh;
            }
            if (lastLiveSpeed > 0) positiveSpeedSamples++;
            if (lastLiveSpeed > maxLiveSpeed) maxLiveSpeed = lastLiveSpeed;
          }
          final live = container.read(workoutSessionProvider);
          // Replay the archived manual Pause before Stop, without changing fixes.
          final epochs =
              session['route_match_metrics_json']['adaptive_tracking']['epochs']
                  as List;
          final pauseUs = (epochs.last as Map)['start_us'] as int;
          await advanceTo(pauseUs);
          await settle(notifier.pauseWorkout());
          await advanceTo(
            DateTime.parse(
              session['ended_at'] as String,
            ).difference(origin).inMicroseconds,
          );
          var stopped = false;
          final stop = notifier.stopWorkout().then((_) => stopped = true);
          for (var i = 0; i < 50 && !stopped; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 100));
          }
          await stop;
          final saved = repo.saved!;
          final audit = jsonDecode(saved.routeMatchMetricsJson);
          if (output.isNotEmpty) {
            File(
              '$output/worker1_replay_${sessionIndex}_$mode.json',
            ).writeAsStringSync(
              jsonEncode({
                'id': saved.id,
                'activity_type': saved.activityType.toLowerCase(),
                'mode': saved.mode,
                'started_at': saved.startedAt.toUtc().toIso8601String(),
                'ended_at': saved.endedAt.toUtc().toIso8601String(),
                'duration_sec': saved.durationSec,
                'moving_time_sec': saved.movingTimeSec,
                'distance_km': saved.distanceKm,
                'steps': saved.steps,
                'avg_speed_kmh': saved.avgSpeedKmh,
                'calories_kcal': saved.caloriesKcal,
                'client_research_result_json':
                    WorkoutRemoteDataSource.buildResearchResult(saved),
              }),
            );
          }
          final segments = jsonDecode(saved.filteredRouteJson) as List;
          final display = buildLivePaceSpeedDisplay(
            speedKmh: lastLiveSpeed,
            avgSpeedKmh: saved.avgSpeedKmh,
            isCycling: true,
            useMetricUnits: true,
            isVi: true,
          );
          final telemetry = WorkoutTelemetryResolver.fromSession(
            saved,
            useMetricUnits: true,
            currentLang: AppLanguage.vi,
          );
          expect(display.value, lastLiveSpeed.toStringAsFixed(1));
          expect(telemetry.isMalformed, false);
          expect(
            telemetry.primaryRateValue,
            saved.avgSpeedKmh.toStringAsFixed(1),
          );
          expect(
            telemetry.caloriesValue,
            '~${saved.caloriesKcal.round()}',
          );
          // ignore: avoid_print
          print(
            'FIELD_UI #$sessionIndex mode=$mode Record=${display.value} ${display.unit} SummaryDetails=${telemetry.primaryRateWithUnit} distance=${telemetry.formattedDistanceWithUnit} calories=${telemetry.caloriesWithUnit} moving=${telemetry.movingTimeFormatted} movingPace=${telemetry.movingPaceFormatted}',
          );
          // Raw replay receipt is captured by the test runner.
          // ignore: avoid_print
          print(
            'FIELD_REPLAY #$sessionIndex mode=$mode refusedLiveSpeed=$refusedLiveSpeed refused=${credit.refusedPositiveEdges} segments=${segments.length} singletons=${segments.where((s) => (s as List).length == 1).length} distanceKm=${saved.distanceKm} moving=${saved.movingTimeSec} calories=${saved.caloriesKcal} avg=${saved.avgSpeedKmh} positiveSpeedSamples=$positiveSpeedSamples maxLive=$maxLiveSpeed lastLive=$lastLiveSpeed liveDistance=${live.distanceMeters} rejected=${audit['adaptive_tracking']['rejected_intervals']} coverage=${jsonEncode(audit['coverage'])}',
          );
          listener.close();
          container.dispose();
          acquisition.dispose();
          await steps.events.close();
          await gps.events.close();
          await tester.pump(Duration.zero);
          // Broad behavior bounds expose near-total lost credit, not an accuracy target.
          // Coordinates, timestamps and native speed remain the untouched archive.
          if (mode == 'rejected-edge') expect(refusedLiveSpeed, 0);
          expect(credit.refusedPositiveEdges, mode == 'rejected-edge' ? 1 : 0);
          expect(segments.length, lessThan(10));
          expect(saved.distanceKm, greaterThan(.3));
          expect(saved.movingTimeSec, greaterThan(100));
          expect(saved.caloriesKcal, greaterThan(0));
          expect(positiveSpeedSamples, greaterThan(100));
          expect(saved.distanceKm * 1000, closeTo(live.distanceMeters, 1e-8));
        },
      );
    }
  }
}
