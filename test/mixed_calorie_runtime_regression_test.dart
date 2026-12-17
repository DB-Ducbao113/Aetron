import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/screen/record_state_layers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/hud/kinetic_live_metric_tile.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_cell.dart';
import 'package:fitness_exercise_application/features/workout/data/models/workout_session_model.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/helpers/history_coverage_cache.dart';
import 'package:fitness_exercise_application/features/history/presentation/widgets/kinetic_history_telemetry_bento.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));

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
  Future<Map<String, dynamic>> captureCheckpointEvidence() async => {};
  @override
  Future<void> logProcessingEvent({
    required String workoutId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {}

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final activity in ['Walking', 'Running', 'Cycling']) {
    for (final variant in ['async-mixed']) {
      if (activity == 'Cycling' &&
          ['native', 'mixed', 'async-mixed'].contains(variant)) {
        continue;
      }
      testWidgets('$activity $variant calorie trajectory', (tester) async {
        var nowUs = 0;
        final clockOrigin = tester.binding.clock.now();
        final asynchronous = variant.startsWith('async');
        int clockUs() => asynchronous
            ? tester.binding.clock.now().difference(clockOrigin).inMicroseconds
            : nowUs;
        final acquisition = _Acquisition(), steps = _Steps(), gps = _Gps();
        final repo = _Repo(), raw = _Coordinator();
        final container = ProviderContainer(
          overrides: [
            currentUserIdProvider.overrideWith((_) => null),
            workoutRecordingClockProvider.overrideWithValue((
              now: () => at(clockUs()),
              stopwatch: () => _Watch(clockUs),
            )),
            iodAcquisitionServiceProvider.overrideWithValue(acquisition),
            stepTrackingServiceProvider.overrideWithValue(steps),
            locationTrackingServiceProvider.overrideWithValue(gps),
            workoutRepositoryProvider.overrideWithValue(repo),
            workoutRecordingCoordinatorProvider.overrideWithValue(raw),
          ],
        );
        final listener = container.listen(workoutSessionProvider, (_, _) {});
        final n = container.read(workoutSessionProvider.notifier);
        final speed = activity == 'Walking'
            ? 1.4
            : activity == 'Running'
            ? 3.0
            : 5.0;
        Position fix(int us, double metres, {bool stationary = false}) =>
            Position(
              latitude: 10 + metres / 111195,
              longitude: 106.7,
              timestamp: at(us),
              accuracy: 3,
              altitude: 0,
              altitudeAccuracy: 1,
              heading: 0,
              headingAccuracy: 1,
              speed: stationary ? 0 : speed,
              speedAccuracy: .2,
            );
        if (variant == 'fallback') {
          n.setUserProfile(heightCm: 170, gender: 'male');
        } else {
          n.setUserProfile(heightCm: 170, weightKg: 70, gender: 'male');
        }
        final nativeFirst = variant == 'native' || variant.endsWith('mixed');
        n.startWorkout(
          activity,
          startupGpsLock: nativeFirst ? null : fix(0, 0),
        );
        await tester.pump();
        n.replayEnvironmentEvent(
          ClassifierEvent(
            nativeFirst
                ? TrackingEnvironment.indoor
                : TrackingEnvironment.outdoor,
            'synthetic QA',
            confidence: 1,
          ),
        );
        final rows = <Map<String, Object?>>[];
        Widget shell(Widget child) => UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: KineticTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [child, const Text('AETRON © — Private QA')],
                ),
              ),
            ),
          ),
        );
        await tester.pumpWidget(
          shell(
            RecordLargeMetricsLayer(
              activityType: activity,
              useMetricUnits: true,
              isVi: true,
            ),
          ),
        );
        Future<void> settle(Future<void> op) async {
          var done = false;
          final future = op.then((_) => done = true);
          for (var i = 0; i < 60 && !done; i++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(const Duration(milliseconds: 1));
          }
          expect(done, isTrue);
          await future;
        }

        int stepTotal = 0;
        if (nativeFirst) {
          steps.events.add(
            WorkoutStepUpdate(
              totalSessionSteps: 0,
              activeSessionSteps: 0,
              deltaSteps: 0,
              currentCadenceSpm: 120,
              avgCadenceSpm: 120,
              timestamp: at(0),
              capturedAt: at(0),
              isPaused: false,
              source: StepSensorSource.iosCoreMotion,
            ),
          );
          await tester.pump();
        }
        for (var second = 1; second <= 300; second++) {
          final paused = variant == 'pause' && second > 60 && second <= 90;
          nowUs = second * 1000000 + (asynchronous ? 90000 : 0);
          if (asynchronous) {
            await tester.pump(Duration(microseconds: nowUs - clockUs()));
          }
          if (variant == 'pause' && second == 61) {
            await settle(n.pauseWorkout());
          }
          if (variant == 'pause' && second == 91) {
            await settle(n.resumeWorkout());
          }
          final native =
              variant == 'native' || variant.endsWith('mixed') && second <= 60;
          if (native) {
            if (second % 5 == 0) {
              stepTotal += 10;
              steps.events.add(
                WorkoutStepUpdate(
                  totalSessionSteps: stepTotal,
                  activeSessionSteps: stepTotal,
                  deltaSteps: 10,
                  currentCadenceSpm: 120,
                  avgCadenceSpm: 120,
                  timestamp: at(nowUs),
                  capturedAt: at(nowUs),
                  nativeDistanceDeltaMeters: 7.0,
                  nativeDistanceStartedAt: at(nowUs - 5000000),
                  isPaused: false,
                  source: StepSensorSource.iosCoreMotion,
                ),
              );
            }
          } else {
            if (variant.endsWith('mixed') && second == 61) {
              n.replayEnvironmentEvent(
                const ClassifierEvent(
                  TrackingEnvironment.outdoor,
                  'synthetic QA',
                  confidence: 1,
                ),
              );
            }
            final active =
                second -
                (variant == 'pause' && second > 60
                    ? (second <= 90 ? second - 60 : 30)
                    : 0);
            gps.events.add(
              fix(
                asynchronous ? second * 1000000 : nowUs,
                variant == 'stationary' ? 0 : active * speed,
                stationary: variant == 'stationary' || paused,
              ),
            );
          }
          await tester.pump();
          if (!asynchronous) await tester.pump(const Duration(seconds: 1));
          if ([1, 5, 15, 30, 60, 75, 90, 95, 120, 180, 300].contains(second)) {
            final state = container.read(workoutSessionProvider);
            final tile = find.byWidgetPredicate(
              (w) => w is KineticLiveMetricTile && w.label == 'Calo',
            );
            final text = find
                .descendant(of: tile, matching: find.byType(Text))
                .evaluate()
                .map((e) => (e.widget as Text).data)
                .toList();
            rows.add({
              't': second,
              'duration': state.durationSeconds,
              'moving': state.movingTimeSeconds,
              'metres': state.distanceMeters,
              'gpsMetres': state.gpsDistanceMeters,
              'nativeMetres': state.stepDistanceMeters,
              'steps': state.stepCount,
              'stateCalories': state.caloriesBurned,
              'stateAvailable': state.liveCaloriesAvailable,
              'status': state.status.name,
              'autoPaused': false,
              'source': state.recordingSource,
              'widgetText': text,
            });
          }
        }
        final live = container.read(workoutSessionProvider);
        await settle(n.stopWorkout());
        final finished = container.read(workoutSessionProvider);
        final saved = repo.saved!;
        final reopened = WorkoutSessionModel.fromJson(
          WorkoutSessionModel.fromEntity(saved).toJson(),
        ).toEntity();
        final audit = jsonDecode(saved.routeMatchMetricsJson);
        final summary = HistoryCoverageCache().computeSummary([reopened]);
        await tester.pumpWidget(
          shell(
            KineticDetailsTelemetryListCard(
              workout: reopened,
              useMetricUnits: true,
              currentLang: AppLanguage.vi,
            ),
          ),
        );
        final detailCell = find.byWidgetPredicate(
          (w) => w is KineticTelemetryMetricCell && w.label == 'Calo',
        );
        final detailText = find
            .descendant(of: detailCell, matching: find.byType(Text))
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .toList();
        await tester.pumpWidget(
          shell(
            KineticHistoryTelemetryBento(
              summary: summary,
              useMetricUnits: true,
              currentLang: AppLanguage.vi,
            ),
          ),
        );
        final historyText = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .toList();
        final result = {
          'activity': activity,
          'variant': variant,
          'rows': rows,
          'liveCalories': live.caloriesBurned,
          'liveAvailable': live.liveCaloriesAvailable,
          'finishedCalories': finished.caloriesBurned,
          'finishedAvailable': finished.liveCaloriesAvailable,
          'savedCalories': saved.caloriesKcal,
          'reopenedCalories': reopened.caloriesKcal,
          'displayCalories': reopened.displayCaloriesKcal,
          'historyCalories': summary.calories,
          'detailText': detailText,
          'historyText': historyText,
          'audit': audit,
        };
        if (Platform.environment['QA_RESULTS'] != null) {
          File(
            '${Platform.environment['QA_RESULTS']}/trajectory-$activity-$variant.json',
          ).writeAsStringSync(
            const JsonEncoder.withIndent('  ').convert(result),
          );
        }
        expect(
          live.caloriesBurned,
          greaterThan(
            rows.firstWhere((r) => r['t'] == 60)['stateCalories'] as int,
          ),
          reason:
              'RED: accepted nonoverlapping supported GPS energy must continue after native handover; eligible GPS support grows while calories freeze',
        );
        expect(saved.caloriesKcal, finished.caloriesBurned.toDouble());
        expect(reopened.caloriesKcal, saved.caloriesKcal);
        if (variant == 'stationary') expect(saved.caloriesKcal, 0);
        await tester.pumpWidget(const SizedBox.shrink());
        listener.close();
        container.dispose();
        acquisition.dispose();
        await steps.events.close();
        await gps.events.close();
        await tester.pump(Duration.zero);
      });
    }
  }
}
