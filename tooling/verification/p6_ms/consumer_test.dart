// Production APIs are exercised from a standalone research fixture.
// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/scientific_result_metadata.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_finalizer.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/details/kinetic_details_telemetry_list_card.dart';
import 'package:fitness_exercise_application/features/workout/presentation/widgets/summary/kinetic_summary_telemetry_grid.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:isar/isar.dart';

final _origin = DateTime.utc(2026, 5, 1);
const _owner = '00000000-0000-4000-8000-000000000001';

typedef _Case = ({
  String id,
  String mode,
  int elapsed,
  int moving,
  int stationary,
  double meters,
  double weight,
  String? metCode,
  double? met,
  String basis,
});

// MET codes and values transcribed from the 2024 Compendium activity tables.
// The Cycling 17 mph signal is below the reviewed 20 mph product cut at 1900ms.
const _cases = <_Case>[
  (
    id: 'walk999',
    mode: 'Walking',
    elapsed: 999,
    moving: 999,
    stationary: 0,
    meters: 1.25,
    weight: 100,
    metCode: '17190',
    met: 3.8,
    basis: 'matched',
  ),
  (
    id: 'walk1900',
    mode: 'Walking',
    elapsed: 1900,
    moving: 1900,
    stationary: 0,
    meters: 3.016266,
    weight: 100,
    metCode: '17200',
    met: 4.8,
    basis: 'matched',
  ),
  (
    id: 'run999',
    mode: 'Running',
    elapsed: 999,
    moving: 999,
    stationary: 0,
    meters: 6.4,
    weight: 100,
    metCode: '12135',
    met: 23,
    basis: 'matched',
  ),
  (
    id: 'run1900',
    mode: 'Running',
    elapsed: 1900,
    moving: 1900,
    stationary: 0,
    meters: 5.945632,
    weight: 100,
    metCode: '12070',
    met: 11,
    basis: 'matched',
  ),
  (
    id: 'cycle999',
    mode: 'Cycling',
    elapsed: 999,
    moving: 999,
    stationary: 0,
    meters: 9.4,
    weight: 120,
    metCode: '01060',
    met: 16.8,
    basis: 'matched',
  ),
  (
    id: 'cycle1900',
    mode: 'Cycling',
    elapsed: 1900,
    moving: 1900,
    stationary: 0,
    meters: 14.439392,
    weight: 100,
    metCode: '01050',
    met: 12,
    basis: 'matched',
  ),
  (
    id: 'walk2000',
    mode: 'Walking',
    elapsed: 2000,
    moving: 2000,
    stationary: 0,
    meters: 2.68224,
    weight: 100,
    metCode: '17190',
    met: 3.8,
    basis: 'matched',
  ),
  (
    id: 'mixed-partial',
    mode: 'Running',
    elapsed: 4000,
    moving: 2000,
    stationary: 0,
    meters: 10,
    weight: 120,
    metCode: null,
    met: null,
    basis: 'mixed',
  ),
  (
    id: 'indoor-partial',
    mode: 'Walking',
    elapsed: 6000,
    moving: 3000,
    stationary: 0,
    meters: 12,
    weight: 120,
    metCode: null,
    met: null,
    basis: 'indoor',
  ),
  (
    id: 'missing',
    mode: 'Cycling',
    elapsed: 1900,
    moving: 0,
    stationary: 0,
    meters: 0,
    weight: 100,
    metCode: null,
    met: null,
    basis: 'missing',
  ),
  (
    id: 'confirmed-zero',
    mode: 'Walking',
    elapsed: 1900,
    moving: 0,
    stationary: 1900,
    meters: 0,
    weight: 100,
    metCode: null,
    met: null,
    basis: 'stationary',
  ),
];

double _speed(_Case c) => c.meters * 3600 / c.elapsed;
int _calories(_Case c) =>
    ((c.met ?? 0) * c.weight * c.moving / 3600000).round();
String _pace(_Case c) {
  final secondsPerKm = (c.elapsed / c.meters).round();
  return '${secondsPerKm ~/ 60}:${(secondsPerKm % 60).toString().padLeft(2, '0')}/km';
}

MeasurementCoverageResolution _read(WorkoutSession s) =>
    ScientificResultMetadata.resolveCoverage(
      s.routeMatchMetricsJson,
      storedDurationSec: s.durationSec,
      storedMovingTimeSec: s.movingTimeSec,
      activityType: s.activityType,
    );

List<Position> _positions(_Case c) {
  if (c.basis == 'indoor') return [];
  return [
    for (final edge in [0, 1])
      Position(
        latitude: 10 + edge * c.meters / 111194.9266,
        longitude: 106,
        timestamp: _origin.add(Duration(milliseconds: edge * c.elapsed)),
        accuracy: 4,
        altitude: 1,
        altitudeAccuracy: 1,
        heading: 0,
        headingAccuracy: 1,
        speed: _speed(c) / 3.6,
        speedAccuracy: .2,
      ),
  ];
}

WorkoutSession _finalize(_Case c) {
  final n = _cases.indexOf(c).toString().padLeft(12, '0');
  final pauseMs = c.id == 'walk1900' ? 1100 : 0;
  final end = _origin.add(Duration(milliseconds: c.elapsed + pauseMs));
  final moving = c.moving == 0
      ? <MicrosecondInterval>[]
      : [MicrosecondInterval(startUs: 0, endUs: c.moving * 1000)];
  final snapshot = MotionCoverageSnapshot(
    elapsedActiveUs: c.elapsed * 1000,
    manualPausedUs: pauseMs * 1000,
    movingIntervalsUs: moving,
    stationaryIntervalsUs: c.stationary == 0
        ? []
        : [MicrosecondInterval(startUs: 0, endUs: c.stationary * 1000)],
    movingIntervalsBySource: {
      if (moving.isNotEmpty)
        (c.basis == 'indoor'
                ? MovingSupportSource.oakEstimatedPositiveIntervals
                : MovingSupportSource.gpsAcceptedEdgeTicks):
            moving,
    },
    wallClockReversalObserved: false,
    hasUnsupportedAggregateSteps: c.basis == 'indoor',
  );
  final stepM = c.basis == 'mixed' ? 4.0 : 0.0;
  return const WorkoutSessionFinalizer()
      .finalize(
        state: WorkoutSessionState(
          status: RecordingState.finished,
          sessionId: '00000000-0000-4000-8000-$n',
          activityType: c.mode,
          trackingMode: c.basis == 'indoor' ? 'indoor' : 'outdoor',
          startedAt: _origin,
          durationSeconds: c.elapsed ~/ 1000,
          movingTimeSeconds: c.moving ~/ 1000,
          distanceMeters: c.meters,
          gpsDistanceMeters: c.basis == 'indoor' ? 0 : c.meters - stepM,
          stepDistanceMeters: stepM,
          caloriesBurned: 17,
        ),
        userId: _owner,
        finishedAt: end,
        caloriesBurned: 17,
        fallbackStrideLengthMeters: .75,
        trackingEngine: const WorkoutTrackingEngine(),
        rawGpsPositions: _positions(c),
        filteredRouteSegments: [],
        userProfile: UserProfile(
          id: 'fixture',
          userId: _owner,
          weightKg: c.weight,
          heightCm: 175,
          gender: 'male',
          createdAt: _origin,
          updatedAt: _origin,
        ),
        motionCoverage: snapshot,
        enableTrajectoryPreprocessing: false,
        enableTrajectoryReconstruction: false,
      )
      .session;
}

Map<String, dynamic> _remoteRow(WorkoutSession s) => {
  'id': s.id,
  'user_id': s.userId,
  'activity_type': s.activityType,
  'mode': s.mode,
  'started_at': s.startedAt.toIso8601String(),
  'ended_at': s.endedAt.toIso8601String(),
  'created_at': s.createdAt.toIso8601String(),
  'duration_sec': s.durationSec,
  'moving_time_sec': s.movingTimeSec,
  'distance_km': s.distanceKm,
  'avg_speed_kmh': s.avgSpeedKmh,
  'calories_kcal': s.caloriesKcal,
  'steps': s.steps,
  'client_research_result_json': WorkoutRemoteDataSource.buildResearchResult(s),
};

List<Map<String, dynamic>> _raw(_Case c) => [
  for (final p in _positions(c))
    {
      'timestamp': p.timestamp.toIso8601String(),
      'latitude': p.latitude,
      'longitude': p.longitude,
      'altitude': p.altitude,
      'speed': p.speed,
      'accuracy': p.accuracy,
      'heading': p.heading,
      'device_source': 'geolocator_position_stream',
    },
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'versioned elapsed partition survives real Isar write and remote DTO read',
    () async {
      final path = await Directory.systemTemp.createTemp('aetron-p6-ms-');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      messenger.setMockMethodCallHandler(channel, (_) async => path.path);
      addTearDown(() async {
        await Isar.getInstance()?.close();
        messenger.setMockMethodCallHandler(channel, null);
        await path.delete(recursive: true);
      });
      final library = Platform.environment['P6_ISAR_NATIVE_LIB']!;
      await Isar.initializeIsarCore(libraries: {Abi.current(): library});
      await LocalDB.init();
      expect(Isar.getInstance()?.directory, path.path);
      final trace = <Map<String, dynamic>>[];
      for (final c in _cases) {
        final session = _finalize(c);
        await LocalDB.saveSession(LocalWorkout.fromEntity(session));
        final local = (await LocalDB.getSessionById(session.id))!.toEntity();
        final row = _remoteRow(local);
        final returned = WorkoutRemoteDataSource.decodeRemoteSession(row);
        final coverage = _read(returned).coverage!;
        expect(_read(local).coverage, _read(session).coverage);
        expect(coverage, _read(session).coverage);
        expect(
          (
            coverage.elapsedActiveMs,
            coverage.supportedMovingMs,
            coverage.confirmedStationaryMs,
            coverage.unknownActiveMs,
            coverage.manualPausedMs,
          ),
          (
            c.elapsed,
            c.moving,
            c.stationary,
            c.elapsed - c.moving - c.stationary,
            c.id == 'walk1900' ? 1100 : 0,
          ),
        );
        expect(
          (
            returned.durationSec,
            returned.movingTimeSec,
            returned.distanceKm,
            returned.caloriesKcal,
          ),
          (
            c.elapsed ~/ 1000,
            c.moving ~/ 1000,
            session.distanceKm,
            session.caloriesKcal,
          ),
        );
        trace.add({
          'id': c.id,
          'row': row,
          'raw': _raw(c),
          'basis': c.basis,
          'oracle_speed_kmh': _speed(c),
          'oracle_kcal': _calories(c),
        });
      }
      final legacy = _finalize(_cases[6]).copyWith(
        id: 'legacy-fixture',
        mode: 'indoor',
        caloriesKcal: 17,
        routeMatchMetricsJson: '{}',
      );
      await LocalDB.saveSession(LocalWorkout.fromEntity(legacy));
      final old = (await LocalDB.getSessionById(legacy.id))!.toEntity();
      final oldRow = _remoteRow(old);
      final remoteOld = WorkoutRemoteDataSource.decodeRemoteSession(oldRow);
      expect(_read(remoteOld).status, CoverageResolutionStatus.legacyAbsent);
      expect(
        (
          remoteOld.durationSec,
          remoteOld.movingTimeSec,
          remoteOld.caloriesKcal,
        ),
        (2, 2, 17),
      );
      trace.add({
        'id': 'legacy',
        'row': oldRow,
        'raw': [],
        'basis': 'legacy',
        'oracle_speed_kmh': 4.828032,
        'oracle_kcal': 17,
      });
      final malformed = _remoteRow(_finalize(_cases[6]));
      final claim =
          malformed['client_research_result_json'] as Map<String, dynamic>;
      final invalid = {
        ...(claim['coverage'] as Map<String, dynamic>),
        'unknown_active_ms': 1,
      };
      claim['coverage'] = invalid;
      (claim['audit'] as Map<String, dynamic>)['coverage'] = invalid;
      expect(
        _read(
          WorkoutRemoteDataSource.decodeRemoteSession(malformed),
        ).isMalformed,
        isTrue,
      );
      trace.add({
        'id': 'contradictory-partition',
        'row': malformed,
        'raw': _raw(_cases[6]),
        'basis': 'malformed',
      });
      final output = Platform.environment['P6_MS_TRACE'];
      if (output != null) await File(output).writeAsString(jsonEncode(trace));
    },
  );

  for (final c in _cases) {
    test('${c.id} finalizer uses exact active milliseconds for saved rate', () {
      expect(_finalize(c).avgSpeedKmh, closeTo(_speed(c), 1e-9));
    });
    test('${c.id} finalizer kcal and MET agree with supported numerator', () {
      final saved = _finalize(c);
      final coverage = _read(saved).coverage!;
      expect(
        (saved.caloriesKcal, coverage.metCodeUsed, coverage.metValueUsed),
        (_calories(c), c.metCode, c.met),
      );
      expect(
        coverage.metricAvailability.calories,
        c.basis == 'matched' || c.basis == 'stationary'
            ? MetricAvailabilityStatus.available
            : MetricAvailabilityStatus.unavailable,
      );
    });
  }

  final workerReadback = Platform.environment['P6_MS_WORKER_READBACK'];
  testWidgets(
    'worker response roundtrip into Summary and Details',
    (tester) async {
      final records =
          jsonDecode(File(workerReadback!).readAsStringSync())
              as Map<String, dynamic>;
      final cycle = WorkoutRemoteDataSource.decodeRemoteSession(
        records['cycle1900'] as Map<String, dynamic>,
      );
      final mixed = WorkoutRemoteDataSource.decodeRemoteSession(
        records['mixed-partial'] as Map<String, dynamic>,
      );
      expect(_read(cycle).coverage!.elapsedActiveMs, 1900);
      expect(
        _read(mixed).coverage!.metricAvailability.calories,
        MetricAvailabilityStatus.unavailable,
      );
      Future<void> mount(Widget widget) => tester.pumpWidget(
        MaterialApp(
          theme: KineticTheme.lightTheme,
          home: Scaffold(body: SingleChildScrollView(child: widget)),
        ),
      );
      await mount(
        KineticDetailsTelemetryListCard(
          workout: mixed,
          useMetricUnits: true,
          currentLang: AppLanguage.en,
        ),
      );
      final calories = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .toList();
      expect(calories[calories.indexOf('Calories') + 1], '--');
      await mount(
        KineticSummaryTelemetryGrid(
          activityType: cycle.activityType,
          durationSeconds: cycle.durationSec,
          movingTimeSeconds: cycle.movingTimeSec,
          avgSpeedKmh: cycle.avgSpeedKmh,
          distanceKm: cycle.distanceKm,
          coverage: _read(cycle).coverage,
          calories: cycle.caloriesKcal.round(),
          steps: cycle.steps,
          useMetricUnits: true,
          currentLang: AppLanguage.en,
        ),
      );
      final values = tester
          .widgetList<Text>(find.byType(Text))
          .map((w) => w.data)
          .toList();
      expect(values[values.indexOf('Avg speed') + 1], '27.4');
    },
    skip: workerReadback == null,
    tags: 'worker-readback',
  );

  for (final c in [_cases[1], _cases[5], _cases[6]]) {
    testWidgets(
      '${c.id} Summary and Details primary rate from persisted inputs',
      (tester) async {
        final s = _finalize(c);
        final cycling = c.mode == 'Cycling';
        final expected = cycling ? _speed(c).toStringAsFixed(1) : _pace(c);
        Future<void> mount(Widget widget) => tester.pumpWidget(
          MaterialApp(
            theme: KineticTheme.lightTheme,
            home: Scaffold(body: SingleChildScrollView(child: widget)),
          ),
        );
        String following(String label) {
          final text = tester
              .widgetList<Text>(find.byType(Text))
              .map((w) => w.data)
              .toList();
          final i = text.indexOf(label);
          expect(i, greaterThanOrEqualTo(0));
          return text[i + 1]!;
        }

        await mount(
          KineticSummaryTelemetryGrid(
            activityType: s.activityType,
            durationSeconds: s.durationSec,
            movingTimeSeconds: s.movingTimeSec,
            avgSpeedKmh: s.avgSpeedKmh,
            distanceKm: s.distanceKm,
            coverage: _read(s).coverage,
            calories: s.caloriesKcal.round(),
            steps: s.steps,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        );
        final summary = following(cycling ? 'Avg speed' : 'Avg pace');
        await mount(
          KineticDetailsTelemetryListCard(
            workout: s,
            useMetricUnits: true,
            currentLang: AppLanguage.en,
          ),
        );
        final details = following(cycling ? 'Avg Speed' : 'Avg Pace');
        expect(
          (summary, details),
          (expected, cycling ? '$expected km/h' : expected),
        );
      },
    );
  }
}
