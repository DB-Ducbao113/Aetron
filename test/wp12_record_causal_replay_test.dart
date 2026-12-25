import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/core/services/location_tracking_service.dart';
import 'package:fitness_exercise_application/core/services/sensor/forest_oak_step_detector.dart';
import 'package:fitness_exercise_application/core/services/sensor/mock_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/native_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/research_walking_step_sensor_adapter.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:fitness_exercise_application/core/services/step_tracking_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import 'package:fitness_exercise_application/features/iod/data/datasources/native_sensor_platform_channel.dart';
import 'package:fitness_exercise_application/features/iod/data/repositories/iod_experiment_storage.dart';
import 'package:fitness_exercise_application/features/iod/domain/models/iod_record_entry.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/settings/presentation/providers/settings_preferences_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/raw_tracking_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_processing_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/datasources/remote/workout_remote_datasource.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:fitness_exercise_application/features/workout/data/local/schema/local_step_interval.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_providers.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_recording_coordinator.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/prefield_gps.dart';

const _fixture = 'docs/research/wp12_shared_replay_fixture_20261201.json';
const _sha256 =
    'f3297d0228aa741cb5456b6c70f6e0fe479fd48db91383b907c4f3ae6dac829e';
const _workerFixture = 'docs/research/wp05_record_worker_fixture_20261201.json';
const _workerSha256 =
    'ae22fef695783bf0f3e6232d5261ed4066bc00bb6af8b9247d4376d22fa5996d';
const _contractFixture = 'docs/research/wp14_contract_fixture_20261201.json';
const _contractSha256 =
    '10365e4fde6ae12aa5854d8a11ed557b002080c6e732f0c6152e53d2ea0c08f8';
const _futureFixture =
    'docs/research/wp14_future_ingress_fixture_20261201.json';
const _futureSha256 =
    '7a0a2f5d9f79a59dade7e68cfa32bf6343b1af38d82d461fcc62031d2150fdf0';
const _serviceFixture = 'docs/research/wp14_step_service_fixture_20261201.json';
const _serviceSha256 =
    '80c7f24c2d71096c2c15b9248186b4b3f038a0b1a1f5f27eb4c5c95c696d034b';
const _sensorChannel = 'dev.fluttercommunity.plus/sensors';
typedef _Row = Map<String, dynamic>;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final futureIngress = Platform.environment['AETRON_WP14_FUTURE'] == 'true';
  final serviceIngress =
      Platform.environment['AETRON_WP14_STEP_SERVICE'] == 'true';
  final contract =
      serviceIngress ||
      futureIngress ||
      Platform.environment['AETRON_WP14_CONTRACT'] == 'true';
  final strict = Platform.environment['AETRON_WP14_STRICT'] == 'true';
  final followingLeg =
      Platform.environment['AETRON_WP05_RECORD_FOLLOWING'] == 'true';
  final bytes = File(
    serviceIngress
        ? _serviceFixture
        : futureIngress
        ? _futureFixture
        : contract
        ? _contractFixture
        : (followingLeg ? _workerFixture : _fixture),
  ).readAsBytesSync();
  final expectedDigest = serviceIngress
      ? _serviceSha256
      : futureIngress
      ? _futureSha256
      : contract
      ? _contractSha256
      : (followingLeg ? _workerSha256 : _sha256);
  if (sha256.convert(bytes).toString() != expectedDigest) {
    throw StateError('Record replay fixture SHA-256 mismatch');
  }
  final fixture = jsonDecode(utf8.decode(bytes)) as _Row;
  final origin = DateTime.parse(fixture['origin_utc'] as String);
  final defaults = (fixture['defaults'] as _Row)['gps'] as _Row;
  final sourceCases = (fixture['cases'] as List).cast<_Row>();
  final cadenceControl =
      Platform.environment['AETRON_WP11_CADENCE_CONTROL'] == 'true';
  if (contract && (followingLeg || cadenceControl)) {
    throw StateError('WP-14 contracts use their own fixed membership');
  }
  if (cadenceControl && followingLeg) {
    throw StateError('Cadence and following-leg comparisons are separate');
  }
  final cadenceBase = cadenceControl
      ? sourceCases.singleWhere(
          (caseRow) => caseRow['id'] == 'C01-immediate-control',
        )
      : null;
  final captureControl =
      Platform.environment['AETRON_WP12_CAPTURE_CONTROL'] == 'true';
  if (captureControl && (contract || followingLeg || cadenceControl)) {
    throw StateError('Capture-time cases need their own result file');
  }
  final cases = captureControl
      ? _captureCases()
      : cadenceBase == null
      ? sourceCases
      : [
          {...cadenceBase, 'id': 'W11-cadence-absent', 'height_cm': 175.0},
          {
            ...cadenceBase,
            'id': 'W11-cadence-120spm',
            'height_cm': 175.0,
            'synthetic_cadence_spm': 120,
          },
        ];
  final output = Platform.environment['AETRON_WP12_RECORD_OUTPUT'];
  final syntheticResults = <_Row>[];
  for (final scenario in prefieldGpsCases(
    includeLong: Platform.environment['AETRON_PREFIELD_LONG'] == 'true',
  )) {
    for (final december in [false, true]) {
      testWidgets(
        'prefield ${scenario.activity} ${scenario.name} ${december ? 'December' : 'adaptive GNSS correction'}',
        (tester) async {
          final runs = <_Row>[];
          final started = Stopwatch()..start();
          final rssBefore = ProcessInfo.currentRss;
          for (var repeat = 0; repeat < 2; repeat++) {
            final wallStart = tester.binding.clock.now();
            Duration elapsed() =>
                tester.binding.clock.now().difference(wallStart);
            DateTime now() => origin.add(elapsed());
            runs.add(
              await _replay(
                tester,
                {
                  'id': 'W05-prefield-${scenario.name}',
                  'mode': scenario.activity,
                  'december_gps': december,
                  'events': scenario.events,
                },
                origin,
                defaults,
                now,
                elapsed,
              ),
            );
          }
          started.stop();
          List<Object?> signature(_Row run) => [
            for (final r in (run['observations'] as List).cast<_Row>())
              [
                r['distance_m'],
                r['source'],
                r['smoothed_lat'],
                r['smoothed_lon'],
              ],
          ];
          expect(
            signature(runs[1]),
            signature(runs[0]),
            reason: 'Repeated replay must agree',
          );
          final run = runs.first;
          final rows = (run['observations'] as List).cast<_Row>();
          expect(rows.first['source'], 'unavailable');
          final claim =
              ((run['worker_input'] as _Row)['workout']
                      as _Row)['client_research_result_json']
                  as _Row;
          final audit = claim['audit'] as _Row;
          final ledger = audit['adaptive_tracking'] as _Row;
          if (!december) {
            expect(audit['gps_algorithm'], 'aekf_4state_p02_bearing_ledger_v1');
          }
          var sum = 0.0;
          var previousEnd = 0;
          for (final interval in (ledger['intervals'] as List).cast<_Row>()) {
            final meters = (interval['meters'] as num).toDouble();
            expect(meters.isFinite && meters >= 0, isTrue);
            expect(interval['start_us'], greaterThanOrEqualTo(previousEnd));
            previousEnd = interval['end_us'] as int;
            sum += meters;
          }
          expect(sum, closeTo(ledger['distance_m'] as num, 1e-7));
          expect(
            (run['persisted'] as List).last['distance_km'],
            rows.last['distance_m'] / 1000,
          );
          var previousDistance = 0.0;
          var squaredError = 0.0;
          var positionCount = 0;
          var stationaryFalseMeters = 0.0;
          var credited = 0;
          var creditedGeometry = 0.0;
          var ownedTruth = 0.0;
          final intervals = (ledger['intervals'] as List).cast<_Row>();
          for (var i = 0; i < rows.length; i++) {
            final row = rows[i], event = scenario.events[i];
            final meters = (row['distance_m'] as num).toDouble();
            expect(meters.isFinite && meters >= previousDistance, isTrue);
            final delta = meters - previousDistance;
            if (event['duplicate'] == true ||
                event['unordered'] == true ||
                event['delayed'] == true ||
                row['status'] == 'paused' ||
                row['source'] == 'unavailable') {
              expect(delta, 0, reason: '${scenario.name} $event');
            }
            if (scenario.activity == 'Cycling') {
              expect(row['step_distance_m'], 0);
            }
            if (event['truth_speed'] == 0) stationaryFalseMeters += delta;
            if (delta > 0) credited++;
            if (scenario.activity == 'Walking' && scenario.name == 'noise') {
              if (delta > 0) {
                final previous = rows[i - 1];
                creditedGeometry += Geolocator.distanceBetween(
                  previous['smoothed_lat'] as double,
                  previous['smoothed_lon'] as double,
                  row['smoothed_lat'] as double,
                  row['smoothed_lon'] as double,
                );
              }
              if (i > 0 && event['kind'] == 'gps') {
                final previous = scenario.events[i - 1];
                if (previous['kind'] == 'gps' &&
                    intervals.any(
                      (span) =>
                          (previous['capture_ms'] as int) * 1000 >=
                              (span['start_us'] as int) &&
                          (event['capture_ms'] as int) * 1000 <=
                              (span['end_us'] as int),
                    )) {
                  ownedTruth += Geolocator.distanceBetween(
                    previous['truth_lat'] as double,
                    previous['truth_lon'] as double,
                    event['truth_lat'] as double,
                    event['truth_lon'] as double,
                  );
                }
              }
            }
            final lat = row['smoothed_lat'] as double?,
                lon = row['smoothed_lon'] as double?;
            if (lat != null && lon != null && event['truth_lat'] != null) {
              final error = Geolocator.distanceBetween(
                lat,
                lon,
                event['truth_lat'] as double,
                event['truth_lon'] as double,
              );
              expect(error.isFinite, isTrue);
              squaredError += error * error;
              positionCount++;
            }
            previousDistance = meters;
          }
          if (scenario.name == 'stationary_drift') {
            expect(stationaryFalseMeters, 0);
          }
          if (scenario.activity == 'Walking' && scenario.name == 'noise') {
            // Reconcile the observed geometry with canonical accounting;
            // never require a filter to hit the synthetic truth distance.
            expect(
              creditedGeometry,
              closeTo(ledger['distance_m'] as num, 1e-7),
            );
          }
          syntheticResults.add({
            'scope':
                'synthetic verification only; host fixture and framework included in timing/RSS',
            'activity': scenario.activity,
            'scenario': scenario.name,
            'algorithm': audit['gps_algorithm'],
            'reference_m': scenario.referenceMeters,
            'distance_m': ledger['distance_m'],
            'distance_error_m':
                (ledger['distance_m'] as num) - scenario.referenceMeters,
            'position_rmse_m': positionCount == 0
                ? null
                : math.sqrt(squaredError / positionCount),
            'stationary_false_m': stationaryFalseMeters,
            'credited_events': credited,
            'raw_gps': rows.last['raw_gps'],
            if (scenario.activity == 'Walking' && scenario.name == 'noise') ...{
              'ledger_measured_ms': ledger['measured_ms'],
              'owned_truth_m': ownedTruth,
              'unowned_truth_m': scenario.referenceMeters - ownedTruth,
              'credited_geometry_m': creditedGeometry,
              'geometry_minus_owned_truth_m': creditedGeometry - ownedTruth,
            },
            if (Platform.environment['AETRON_PREFIELD_TRACE'] == 'true')
              'record_trace': run,
            if (Platform.environment['AETRON_PREFIELD_TRACE'] == 'true')
              'input_events': scenario.events,
            'host_replay_us': started.elapsedMicroseconds,
            'rss_delta_bytes': ProcessInfo.currentRss - rssBefore,
            'repeat_consistent': true,
          });
        },
      );
    }
  }
  tearDownAll(() {
    final path = Platform.environment['AETRON_PREFIELD_OUTPUT'];
    if (path != null) {
      File(path).writeAsStringSync(jsonEncode(syntheticResults));
    }
  });

  testWidgets(
    'adaptive GNSS correction rejection and recovery cannot credit predicted GPS distance',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final result = await _replay(
        tester,
        {
          'id': 'W05-refinement-correction-rejection',
          'mode': 'Cycling',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            for (final (i, lat, lon) in [
              (0, 10.0, 106.0),
              (1, 10.00018, 106.0),
              (2, 10.00018, 106.00018),
              (3, 10.00018, 106.00036),
              (4, 10.00018, 106.00054),
              // A real capture gap permits a fresh filter anchor.
              (10, 10.00018, 106.00162),
              (11, 10.00018, 106.00180),
            ])
              {
                'kind': 'gps',
                'receipt_ms': 100 + i * 1000,
                'capture_ms': 100 + i * 1000,
                'lat': lat,
                'lon': lon,
                'hacc_m': 1.0,
                'speed_ms': 20.0,
              },
            {'kind': 'stop', 'receipt_ms': 12000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final observations = (result['observations'] as List).cast<_Row>();
      _Row at(int ms) => observations.singleWhere((r) => r['receipt_ms'] == ms);
      expect(at(1100)['distance_m'], greaterThan(0));
      expect(at(2100)['distance_m'], at(1100)['distance_m']);
      // A transient rejection keeps GPS ownership during the loss dwell;
      // ownership never grants distance for the rejected/predicted fix.
      expect(at(2100)['source'], 'gps');
      expect(at(3100)['distance_m'], at(2100)['distance_m']);
      expect(
        at(2100)['route_points_in_state'],
        at(1100)['route_points_in_state'],
      );
      expect(at(2100)['step_distance_m'], 0);
      expect(at(3100)['step_distance_m'], 0);
      expect(at(4100)['distance_m'], at(3100)['distance_m']);
      expect(at(10100)['distance_m'], at(4100)['distance_m']);
      expect(
        at(11100)['distance_m'],
        greaterThan(at(10100)['distance_m'] as num),
      );
      expect(at(12000)['distance_m'], at(11100)['distance_m']);
      final worker = result['worker_input'] as _Row;
      final claim =
          (worker['workout'] as _Row)['client_research_result_json'] as _Row;
      final ledger = (claim['audit'] as _Row)['adaptive_tracking'] as _Row;
      expect(ledger['distance_m'], at(11100)['distance_m']);
      for (final edge in (ledger['intervals'] as List).cast<_Row>()) {
        if ((edge['meters'] as num) <= 0) continue;
        expect(
          (edge['end_us'] as int) <= 1100000 ||
              (edge['start_us'] as int) >= 10100000,
          isTrue,
          reason: 'No credited edge may cross the rejected/recovery span',
        );
      }
      expect(
        (result['persisted'] as List).last['distance_km'],
        closeTo((at(11100)['distance_m'] as num) / 1000, 1e-10),
      );
    },
  );

  test('approved Record replay fixture identity', () {
    expect(sha256.convert(bytes).toString(), expectedDigest);
    expect(
      cases.length,
      contract
          ? (serviceIngress ? 2 : (futureIngress ? 6 : 23))
          : (captureControl
                ? 9
                : (cadenceControl ? 2 : (followingLeg ? 3 : 17))),
    );
  });

  testWidgets(
    'Record uses the filtered GPS geometry for canonical distance and display',
    (tester) async {
      for (final (count, longitudeStep, speed) in [
        (2, .00004, 4.0),
        (5, .0001, 12.0),
      ]) {
        final wallStart = tester.binding.clock.now();
        Duration elapsed() => tester.binding.clock.now().difference(wallStart);
        DateTime now() => origin.add(elapsed());
        final observations = await _replay(
          tester,
          {
            'id': 'W05-adaptive-filtered-ledger',
            'december_gps': true,
            'mode': 'Cycling',
            'events': [
              {'kind': 'start_gps', 'receipt_ms': 0},
              for (var i = 0; i < count; i++)
                {
                  'kind': 'gps',
                  'receipt_ms': 100 + i * 1000,
                  'capture_ms': 100 + i * 1000,
                  'lat': 10.0,
                  'lon': 106.0 + i * longitudeStep,
                  'hacc_m': 4.0,
                  'speed_ms': speed,
                },
              {'kind': 'stop', 'receipt_ms': 5000},
            ],
          },
          origin,
          defaults,
          now,
          elapsed,
        );
        final worker = observations['worker_input'] as _Row;
        final claim =
            (worker['workout'] as _Row)['client_research_result_json'] as _Row;
        final audit = claim['audit'] as _Row;
        final route = claim['filtered_route'] as List;
        var geometryMeters = 0.0;
        for (final segment in route.cast<List>()) {
          for (var i = 1; i < segment.length; i++) {
            final a = segment[i - 1] as Map, b = segment[i] as Map;
            geometryMeters += Geolocator.distanceBetween(
              (a['lat'] as num).toDouble(),
              (a['lng'] as num).toDouble(),
              (b['lat'] as num).toDouble(),
              (b['lng'] as num).toDouble(),
            );
          }
        }
        final snapshot = audit['adaptive_tracking'] as _Row;
        expect(snapshot['distance_m'], greaterThan(0));
        expect(snapshot['distance_m'], closeTo(geometryMeters, 1e-6));
        // Cycling uses the selected causal quality subset and Haversine;
        // no smoothing superiority requirement belongs in this contract.
        expect(
          snapshot['distance_m'],
          closeTo(
            Geolocator.distanceBetween(
              10,
              106,
              10,
              106 + (count - 1) * longitudeStep,
            ),
            1e-6,
          ),
        );
        _writeCanonicalRecordFixture(worker);
      }
    },
  );

  testWidgets(
    'Record expires GPS support before a recovery between clock ticks',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final result = await _replay(
        tester,
        {
          'id': 'W05-recovery-ticker-boundary',
          'december_gps': true,
          'mode': 'Running',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            for (final t in [500, 1500, 6600, 7600, 8600])
              {
                'kind': 'gps',
                'receipt_ms': t,
                'capture_ms': t,
                'lat': 10.0,
                'lon': 106.0,
                'speed_ms': 3.0,
                'hacc_m': 5.0,
              },
            {'kind': 'stop', 'receipt_ms': 9000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final gps = (result['observations'] as List)
          .cast<_Row>()
          .where((r) => r['kind'] == 'gps')
          .toList();
      expect(gps[2]['source'], 'unavailable');
      expect(gps.last['distance_m'], closeTo(6, 1e-10));
      _writeCanonicalRecordFixture(result['worker_input'] as _Row);
    },
  );

  testWidgets(
    'Record integrates filtered Running speed once and preserves separate map geometry',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final observations = await _replay(
        tester,
        {
          'id': 'W05-final-running-speed',
          'december_gps': true,
          'mode': 'Running',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            for (var i = 0; i < 4; i++)
              {
                'kind': 'gps',
                'receipt_ms': 100 + i * 1000,
                'capture_ms': 100 + i * 1000,
                'lat': 10.0,
                'lon': 106.0 + i * .00004,
                'hacc_m': 4.0,
                'speed_ms': 3.0,
              },
            {'kind': 'stop', 'receipt_ms': 5000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final worker = observations['worker_input'] as _Row;
      final claim =
          (worker['workout'] as _Row)['client_research_result_json'] as _Row;
      final snapshot = (claim['audit'] as _Row)['adaptive_tracking'] as _Row;
      expect(snapshot['distance_m'], closeTo(9, 1e-8));
      expect(
        Geolocator.distanceBetween(10, 106, 10, 106.00012),
        greaterThan(12),
      );
      expect(
        (observations['persisted'] as List).last['distance_km'],
        closeTo(.009, 1e-10),
      );
      _writeCanonicalRecordFixture(worker);
    },
  );

  testWidgets(
    'Running zero speed and repeated coordinates do not hide a stop interval',
    (tester) async {
      for (final speeds in [
        [3.0, 0.0, 3.0],
        [3.0, 3.0, 3.0],
      ]) {
        final wallStart = tester.binding.clock.now();
        Duration elapsed() => tester.binding.clock.now().difference(wallStart);
        DateTime now() => origin.add(elapsed());
        final observations = await _replay(
          tester,
          {
            'id': 'W05-final-running-stationary-geometry',
            'december_gps': true,
            'mode': 'Running',
            'events': [
              {'kind': 'start_gps', 'receipt_ms': 0},
              for (var i = 0; i < 3; i++)
                {
                  'kind': 'gps',
                  'receipt_ms': 100 + i * 1000,
                  'capture_ms': 100 + i * 1000,
                  'lat': 10.0,
                  'lon': 106.0,
                  'hacc_m': 4.0,
                  'speed_ms': speeds[i],
                },
              {'kind': 'stop', 'receipt_ms': 4000},
            ],
          },
          origin,
          defaults,
          now,
          elapsed,
        );
        final worker = observations['worker_input'] as _Row;
        final claim =
            (worker['workout'] as _Row)['client_research_result_json'] as _Row;
        final snapshot = (claim['audit'] as _Row)['adaptive_tracking'] as _Row;
        expect(snapshot['distance_m'], closeTo(speeds[1] + speeds[2], 1e-8));
        _writeCanonicalRecordFixture(worker);
      }
    },
  );

  testWidgets(
    'Android Walking uses measured height Pratama during GNSS outage and saves exclusive distance',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final observations = await _replay(
        tester,
        {
          'id': 'W05-final-android-walking',
          'synthetic_motion': true,
          'mode': 'Walking',
          'height_cm': 180.0,
          'gender': 'male',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            {
              'kind': 'step_delivery',
              'receipt_ms': 1,
              'capture_ms': 1,
              'delta_steps': 0,
              'source': 'android',
            },
            {'kind': 'gps', 'receipt_ms': 100, 'capture_ms': 100},
            for (var i = 0; i < 5; i++)
              {
                'kind': 'step_delivery',
                'receipt_ms': 13000 + i * 1000,
                'capture_ms': 13000 + i * 1000,
                'delta_steps': i == 0 ? 8 : 2,
                'source': 'android',
              },
            {'kind': 'stop', 'receipt_ms': 18000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final worker = observations['worker_input'] as _Row;
      final claim =
          (worker['workout'] as _Row)['client_research_result_json'] as _Row;
      final snapshot = (claim['audit'] as _Row)['adaptive_tracking'] as _Row;
      final audit = claim['audit'] as _Row;
      expect(
        audit['step_distance_source'],
        'android_pratama_population_estimate',
      );
      expect(audit['distance_authority_version'], 2);
      expect(
        (audit['step_distance_sources_m']
            as _Row)['android_pratama_population_estimate'],
        closeTo(16 * .415 * 1.8, 1e-8),
      );
      // All 16 native counts have aligned gait, including the first eight.
      final rows = (observations['observations'] as List).cast<_Row>();
      final deliveries = rows
          .where((row) => row['kind'] == 'step_delivery')
          .toList();
      expect(deliveries.map((row) => row['steps']), [0, 8, 10, 12, 14, 16]);
      for (final row in deliveries.skip(1)) {
        expect(
          row['step_distance_m'],
          closeTo((row['steps'] as num) * .415 * 1.8, 1e-8),
        );
        expect(row['distance_m'], row['step_distance_m']);
      }
      expect(rows.last['steps'], 16);
      expect((observations['persisted'] as List).last['steps'], 16);
      expect(snapshot['distance_m'], closeTo(16 * .415 * 1.8, 1e-8));
      expect(snapshot['distance_m'], rows.last['step_distance_m']);
      final intervals = (snapshot['intervals'] as List).cast<_Row>();
      expect(intervals.map((edge) => edge['source']).toSet(), {'motion'});
      for (var i = 1; i < intervals.length; i++) {
        expect(
          intervals[i]['start_us'],
          greaterThanOrEqualTo(intervals[i - 1]['end_us']),
        );
      }
      expect(
        (observations['persisted'] as List).last['distance_km'],
        closeTo(16 * .415 * 1.8 / 1000, 1e-10),
      );
      _writeCanonicalRecordFixture(worker);
    },
  );

  testWidgets(
    'Record credits native capture spans once and saves the same canonical total',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final observations = await _replay(
        tester,
        {
          'id': 'W05-adaptive-native-ledger',
          'synthetic_motion': true,
          'mode': 'Running',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            {
              'kind': 'step_delivery',
              'receipt_ms': 1,
              'capture_ms': 1,
              'delta_steps': 0,
              'source': 'native',
            },
            {'kind': 'gps', 'receipt_ms': 100, 'capture_ms': 100},
            for (final (receipt, capture, start) in [
              (13000, 12900, 12000),
              (14000, 13900, 12900),
              (15000, 14900, 13900),
              (17000, 16900, 15900),
              (18000, 17900, 16900),
              (19000, 18900, 17900),
              (19100, 18900, 17900),
            ])
              {
                'kind': 'step_delivery',
                'receipt_ms': receipt,
                'capture_ms': capture,
                'delta_steps': receipt == 13000 ? 8 : 0,
                'source': 'native',
                'native_distance_m': 2.0,
                'native_start_ms': start,
              },
            {'kind': 'stop', 'receipt_ms': 20000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final saved = (observations['persisted'] as List).last as _Row;
      // Owner 2026-12-14/15: missing zero callback / first positive native batch
      // must not be discarded as an anchor; all 6 unique 2.0 m spans count once
      // (the 19100 duplicate of 19000 is deduplicated).
      expect(saved['distance_km'], .012);
      final rows = (observations['observations'] as List).cast<_Row>();
      expect(rows[8]['distance_m'], 12);
      expect(rows[9]['distance_m'], 12);
      final worker = observations['worker_input'] as _Row;
      final claim =
          (worker['workout'] as _Row)['client_research_result_json'] as _Row;
      final snapshot = (claim['audit'] as _Row)['adaptive_tracking'] as _Row;
      expect(snapshot['distance_m'], 12);
      expect(snapshot['distance_availability'], 'partial_estimate');
      _writeCanonicalRecordFixture(worker);
    },
  );

  testWidgets('Running missing GNSS speed uses available native fallback', (
    tester,
  ) async {
    final fixture = jsonDecode(File(_fixture).readAsStringSync()) as _Row;
    final origin = DateTime.parse(fixture['origin_utc'] as String);
    final defaults = (fixture['defaults'] as _Row)['gps'] as _Row;
    final wallStart = tester.binding.clock.now();
    Duration elapsed() => tester.binding.clock.now().difference(wallStart);
    DateTime now() => origin.add(elapsed());
    final result = await _replay(
      tester,
      {
        'id': 'W05-independent-missing-running-speed',
        'synthetic_motion': true,
        'mode': 'Running',
        'height_cm': 175.0,
        'gender': 'male',
        'synthetic_cadence_spm': 180,
        'events': [
          {'kind': 'start_gps', 'receipt_ms': 0},
          {
            'kind': 'step_delivery',
            'receipt_ms': 500,
            'capture_ms': 500,
            'delta_steps': 0,
            'source': 'android',
          },
          for (var i = 1; i <= 8; i++) ...[
            {
              'kind': 'gps',
              'receipt_ms': i * 1000 - 50,
              'capture_ms': i * 1000 - 50,
              'lat': 10.0,
              'lon': 106.0 + i * .00002,
              'speed_ms': -1.0,
              'hacc_m': 5.0,
            },
            {
              'kind': 'step_delivery',
              'receipt_ms': i * 1000 + 10,
              'capture_ms': i * 1000 + 10,
              'delta_steps': 3,
              'source': 'android',
            },
          ],
          {'kind': 'stop', 'receipt_ms': 9000},
        ],
      },
      origin,
      defaults,
      now,
      elapsed,
    );
    final rows = (result['observations'] as List).cast<_Row>();
    final steps = rows.where((r) => r['kind'] == 'step_delivery').toList();
    final held = steps.singleWhere((row) => row['receipt_ms'] == 5010);
    final before = steps.singleWhere((row) => row['receipt_ms'] == 4010);
    expect(held['current_cadence_spm'], 180);
    expect(held['steps'], (before['steps'] as int) + 3);
    expect(held['distance_m'], greaterThan(before['distance_m'] as num));
    expect(held['source'], 'step_fallback');
    expect(steps.last['steps'], greaterThan(held['steps'] as int));
    _writeCanonicalRecordFixture(result['worker_input'] as _Row);
    expect(
      steps.last['source'],
      'step_fallback',
      reason:
          'Admitted route coordinates do not supply speed-derived GPS distance',
    );
  });

  for (final activity in ['Walking', 'Running']) {
    testWidgets(
      '$activity rejects corrupt startup and recovers without poisoned preprocessing',
      (tester) async {
        final wallStart = tester.binding.clock.now();
        Duration elapsed() => tester.binding.clock.now().difference(wallStart);
        DateTime now() => origin.add(elapsed());
        final result = await _replay(
          tester,
          {
            'id': 'quality-startup-$activity',
            'mode': activity,
            'events': [
              {
                'kind': 'start_gps',
                'receipt_ms': 0,
                'capture_ms': 0,
                'startup_lock': true,
                'speed_ms': 81.0,
                'hacc_m': 1.0,
              },
              for (var i = 1; i <= 5; i++)
                {
                  'kind': 'gps',
                  'receipt_ms': i * 1000,
                  'capture_ms': i * 1000,
                  'lat': 10.0,
                  'lon': 106.0 + i * .000018,
                  'speed_ms': i == 1 ? 81.0 : 2.0,
                  'hacc_m': 1.0,
                },
              {'kind': 'stop', 'receipt_ms': 6000},
            ],
          },
          origin,
          defaults,
          now,
          elapsed,
        );
        final rows = (result['observations'] as List).cast<_Row>();
        expect(rows.first['route_points_in_state'], 0);
        final gps = rows.where((r) => r['kind'] == 'gps').toList();
        expect(gps.first['route_points_in_state'], 0);
        expect(gps[2]['source'], 'gps');
        expect(gps.last['distance_m'], greaterThan(0));
        _writeCanonicalRecordFixture(result['worker_input'] as _Row);
      },
    );
  }

  testWidgets(
    'precise Walking U-turn remains GPS through actual default preprocessing',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final result = await _replay(
        tester,
        {
          'id': 'quality-precise-turn',
          'mode': 'Walking',
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            for (var i = 0; i < 5; i++)
              {
                'kind': 'gps',
                'receipt_ms': 1000 + 4000 * i,
                'capture_ms': 1000 + 4000 * i,
                'lat': 10.0,
                'lon': 106.0 + [0.0, .000073, .000146, .000073, 0.0][i],
                'speed_ms': 2.0,
                'hacc_m': 1.0,
              },
            {'kind': 'stop', 'receipt_ms': 18000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final gps = (result['observations'] as List)
          .cast<_Row>()
          .where((r) => r['kind'] == 'gps')
          .toList();
      expect(gps[3]['source'], 'gps');
      expect(gps[3]['distance_m'], greaterThan(gps[2]['distance_m'] as num));
      expect(gps.last['distance_m'], greaterThan(gps[2]['distance_m'] as num));
      _writeCanonicalRecordFixture(result['worker_input'] as _Row);
    },
  );

  for (final activity in ['Walking', 'Running']) {
    testWidgets(
      '$activity real Record classifies and switches repeatedly with default rules',
      (tester) async {
        final wallStart = tester.binding.clock.now();
        Duration elapsed() => tester.binding.clock.now().difference(wallStart);
        DateTime now() => origin.add(elapsed());
        final result = await _replay(
          tester,
          {
            'id': 'W05-adaptive-default-$activity',
            'synthetic_motion': true,
            'mode': activity,
            'height_cm': 175.0,
            'gender': 'male',
            'synthetic_cadence_spm': 180,
            'events': [
              {'kind': 'start_gps', 'receipt_ms': 0},
              for (var i = 1; i <= 48; i++) ...[
                {
                  'kind': 'magnetic',
                  'receipt_ms': i * 1000 - 100,
                  'capture_ms': i * 1000 - 100,
                  'magnitude': (i > 12 && i <= 24 || i > 36)
                      ? (i.isEven ? 40.0 : 60.0)
                      : 50.0,
                },
                {
                  'kind': 'gps',
                  'receipt_ms': i * 1000 - 50,
                  'capture_ms': i * 1000 - 50,
                  'lat': 10.0,
                  'lon': 106.0 + i * .00002,
                  'speed_ms': 2.0,
                  'hacc_m': (i > 12 && i <= 24 || i > 36) ? 100.0 : 5.0,
                },
                {
                  'kind': 'step_delivery',
                  'receipt_ms': i * 1000 + 10,
                  'capture_ms': i * 1000 + 10,
                  'delta_steps': 3,
                  'source': 'android',
                },
              ],
              {'kind': 'stop', 'receipt_ms': 49000},
            ],
          },
          origin,
          defaults,
          now,
          elapsed,
        );
        final rows = (result['observations'] as List).cast<_Row>();
        final steps = rows.where((r) => r['kind'] == 'step_delivery').toList();
        expect(steps[11]['environment'], 'outdoor');
        expect(steps[23]['environment'], 'indoor');
        expect(steps[35]['environment'], 'outdoor');
        expect(steps[47]['environment'], 'indoor');
        expect(steps[11]['source'], 'gps');
        expect(steps[23]['source'], 'step_fallback');
        expect(steps[35]['source'], 'gps');
        expect(steps[47]['source'], 'step_fallback');
        expect(steps[47]['step_distance_m'], greaterThan(0));
        expect(
          steps[47]['iod_model'],
          'aetron-rule-temporal-advio-development-v1',
        );
        final worker = result['worker_input'] as _Row;
        final claim =
            (worker['workout'] as _Row)['client_research_result_json'] as _Row;
        final audit = claim['audit'] as _Row;
        final ledger = audit['adaptive_tracking'] as _Row;
        final intervals = (ledger['intervals'] as List).cast<_Row>();
        for (var i = 1; i < intervals.length; i++) {
          expect(
            intervals[i]['start_us'],
            greaterThanOrEqualTo(intervals[i - 1]['end_us']),
          );
        }
        expect(intervals.map((r) => r['source']).toSet(), {'gps', 'motion'});
        final finalDistance =
            (result['persisted'] as List).last['distance_km'] as double;
        expect(
          finalDistance * 1000,
          closeTo(ledger['distance_m'] as double, 1e-8),
        );
        expect(
          ledger['distance_m'],
          closeTo(steps.last['distance_m'] as double, 1e-8),
        );
        _writeCanonicalRecordFixture(worker);
      },
    );
  }

  testWidgets('Running trusts native counts and cadence during GPS loss', (
    tester,
  ) async {
    final wallStart = tester.binding.clock.now();
    Duration elapsed() => tester.binding.clock.now().difference(wallStart);
    DateTime now() => origin.add(elapsed());
    final observations = await _replay(
      tester,
      {
        'id': 'running-native-with-xu-observations',
        'mode': 'Running',
        'height_cm': 175.0,
        'synthetic_cadence_spm': 168,
        'events': [
          {'kind': 'start_gps', 'receipt_ms': 0},
          {'kind': 'gps', 'receipt_ms': 100, 'capture_ms': 100},
          {
            'kind': 'step_delivery',
            'receipt_ms': 1500,
            'capture_ms': 1400,
            'delta_steps': 0,
            'observed_xu_steps': 5,
            'source': 'xu',
          },
          {
            'kind': 'step_delivery',
            'receipt_ms': 13000,
            'capture_ms': 12900,
            'delta_steps': 8,
            'source': 'native',
          },
          {
            'kind': 'step_delivery',
            'receipt_ms': 13300,
            'capture_ms': 13200,
            'delta_steps': 0,
            'observed_xu_steps': 3,
            'source': 'xu',
          },
          {'kind': 'stop', 'receipt_ms': 14500},
        ],
      },
      origin,
      defaults,
      now,
      elapsed,
    );
    final rows = (observations['observations'] as List).cast<_Row>();
    final firstXu = rows[2];
    final native = rows[3];
    final secondXu = rows[4];
    expect(firstXu['steps'], 0);
    expect(firstXu['source'], 'gps');
    expect(native['steps'], 8);
    expect(native['current_cadence_spm'], greaterThan(0));
    expect(native['source'], 'step_fallback');
    // Running GPS loss trusts native counts and computes distance from the
    // Renaudin/RBDS height-cadence formula (independent of production output).
    const expectedStepM =
        1.75 * (0.3210564550962659 * 168 / 60 + 0.7252540911327735) -
        1.680950042382748;
    const expectedDistanceM = 8 * expectedStepM;
    expect(native['step_distance_m'], closeTo(expectedDistanceM, 1e-10));
    expect(secondXu['xu_steps'], 8);
    expect(secondXu['steps'], 8);
    expect(secondXu['current_cadence_spm'], greaterThan(0));
    expect(secondXu['step_distance_m'], closeTo(expectedDistanceM, 1e-10));
    expect(secondXu['raw_steps'], 16);
    final saved = (observations['persisted'] as List).last as _Row;
    final claim =
        ((observations['worker_input'] as _Row)['workout']
                as _Row)['client_research_result_json']
            as _Row;
    final motion = (claim['audit'] as _Row)['motion_validation'] as _Row;
    // Owner 2026-12-15: native hardware counts require no IMU rhythm.
    expect(motion['accepted_steps'], 8);
    expect(motion['uncertain_steps'], 0);
    expect(saved['steps'], 8);
    expect(saved['distance_km'], closeTo(expectedDistanceM / 1000, 1e-10));
    final workerPath = Platform.environment['AETRON_P0_WORKER_INPUT'];
    if (workerPath != null) {
      File(
        workerPath,
      ).writeAsStringSync(jsonEncode(observations['worker_input']));
    }
  });

  testWidgets(
    'awaitingFreshGpsEdge preserves eligible delayed native gap windows and reanchors GPS without duplicate credit',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      const heightCm = 175.0;
      const cadenceSpm = 168;
      const expectedStepM =
          1.75 * (0.3210564550962659 * cadenceSpm / 60 + 0.7252540911327735) -
          1.680950042382748;
      final observations = await _replay(
        tester,
        {
          'id': 'running-awaiting-fresh-gps-edge-delayed-native-gaps',
          'mode': 'Running',
          'height_cm': heightCm,
          'synthetic_cadence_spm': cadenceSpm,
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            {
              'kind': 'gps',
              'receipt_ms': 100,
              'capture_ms': 100,
              'lat': 10.0,
              'lon': 106.0,
              'speed_ms': 2.5,
            },
            // Within 5 s GPS freshness window: must NOT steal the active GPS span.
            {
              'kind': 'step_delivery',
              'receipt_ms': 3100,
              'capture_ms': 3000,
              'delta_steps': 4,
              'source': 'native',
            },
            // GPS stopped before next edge; 100 ms delayed receipt past 5 s budget.
            {
              'kind': 'step_delivery',
              'receipt_ms': 6100,
              'capture_ms': 6000,
              'delta_steps': 6,
              'source': 'native',
            },
            // 3 s delayed native receipt covering the continuing unmeasured gap.
            {
              'kind': 'step_delivery',
              'receipt_ms': 15000,
              'capture_ms': 12000,
              'delta_steps': 6,
              'source': 'native',
            },
            {'kind': 'pause', 'receipt_ms': 15500},
            {'kind': 'resume', 'receipt_ms': 18000},
            // Subsequent GPS fixes reanchor cleanly without bridging the native gap.
            {
              'kind': 'gps',
              'receipt_ms': 18500,
              'capture_ms': 18500,
              'lat': 10.0005,
              'lon': 106.0,
              'speed_ms': 2.5,
            },
            {
              'kind': 'gps',
              'receipt_ms': 19500,
              'capture_ms': 19500,
              'lat': 10.000525,
              'lon': 106.0,
              'speed_ms': 2.5,
            },
            {'kind': 'stop', 'receipt_ms': 20000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final rows = (observations['observations'] as List).cast<_Row>();
      _Row at(int ms) => rows.singleWhere((row) => row['receipt_ms'] == ms);
      expect(
        at(3100)['step_distance_m'],
        0,
        reason: 'fresh GPS budget (<5 s) prevents stealing active GPS span',
      );
      expect(
        at(6100)['step_distance_m'],
        closeTo(6 * expectedStepM, 1e-10),
        reason: '100 ms delayed native batch after GPS loss fills unmeasured gap',
      );
      expect(
        at(15000)['step_distance_m'],
        closeTo(12 * expectedStepM, 1e-10),
        reason: '3 s delayed native batch fills continuing unmeasured gap',
      );
      expect(at(15500)['step_distance_m'], closeTo(12 * expectedStepM, 1e-10));
      expect(at(18000)['step_distance_m'], closeTo(12 * expectedStepM, 1e-10));
      expect(
        at(18500)['distance_m'],
        closeTo(12 * expectedStepM, 1e-10),
        reason: 'recovery GPS fix after native gap must reanchor with zero credit',
      );
      final postResumeGps =
          (at(19500)['distance_m'] as num) - (at(18500)['distance_m'] as num);
      expect(postResumeGps, greaterThan(0));
      expect(
        postResumeGps,
        lessThan(10),
        reason: 'must only credit the post-resume edge, never duplicate the gap',
      );
      final saved = (observations['persisted'] as List).last as _Row;
      expect(saved['steps'], 16);
      expect(
        saved['distance_km'],
        closeTo((12 * expectedStepM + postResumeGps) / 1000, 1e-10),
      );
    },
  );

  testWidgets(
    'Walking rejects fully bracketed stationary Oak counts and keeps recovery',
    (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      _Row gps(int ms, double speed, double lat) => {
        'kind': 'gps',
        'receipt_ms': ms,
        'capture_ms': ms,
        'speed_ms': speed,
        'lat': lat,
      };
      _Row oak(int ms, int delta, List<List<int>> support) => {
        'kind': 'step_delivery',
        'receipt_ms': ms,
        'capture_ms': ms,
        'delta_steps': delta,
        'support': support,
      };
      final observations = await _replay(
        tester,
        {
          'id': 'W14-walking-stationary-oak-custody',
          'mode': 'Walking',
          'synthetic_cadence_spm': 66,
          'events': [
            {'kind': 'start_gps', 'receipt_ms': 0},
            for (var ms = 100; ms <= 6100; ms += 1000) gps(ms, 0, 10),
            oak(6200, 5, [
              [2100000, 5100000],
            ]),
            oak(6250, 2, [
              [5800000, 6240000],
            ]),
            gps(7100, 0.35, 10.000003),
            gps(8100, 0.35, 10.000006),
            gps(9100, 0.35, 10.000009),
            oak(9200, 3, [
              [5600000, 6000000],
              [7000000, 9100000],
            ]),
            gps(10100, 0.8, 10.000016),
            gps(11100, 1.2, 10.000027),
            oak(11200, 4, [
              [10000000, 11000000],
            ]),
            {'kind': 'stop', 'receipt_ms': 12000},
          ],
        },
        origin,
        defaults,
        now,
        elapsed,
      );
      final rows = (observations['observations'] as List).cast<_Row>();
      _Row at(int ms) => rows.singleWhere((row) => row['receipt_ms'] == ms);
      expect(at(6200)['steps'], 0, reason: 'stationary count has no authority');
      expect(at(6200)['raw_steps'], 5, reason: 'preserve the raw observation');
      expect(at(6200)['moving_sec'], 0);
      expect(at(6200)['step_distance_m'], 0);
      expect(at(6200)['current_cadence_spm'], 0);
      expect(
        at(6250)['steps'],
        2,
        reason:
            'Owner 2026-12-15: unbracketed post-stationary capture needs no IMU rhythm wait',
      );
      expect(
        at(9200)['steps'],
        5,
        reason: 'Owner 2026-12-15: plausible native captures need no rhythm',
      );
      expect(
        at(11200)['steps'],
        9,
        reason: 'native counts survive partial GPS recovery',
      );
      expect(at(11200)['gps_distance_m'], greaterThan(0));
      expect(at(11200)['current_cadence_spm'], greaterThan(0));
      final saved = (observations['persisted'] as List).last as _Row;
      final claim =
          ((observations['worker_input'] as _Row)['workout']
                  as _Row)['client_research_result_json']
              as _Row;
      final audit = claim['audit'] as _Row;
      final motion = audit['motion_validation'] as _Row;
      // Stationary veto remains; later valid dynamic captures trust native counts.
      expect(saved['steps'], 9);
      expect(motion['uncertain_steps'], 0);
      expect(motion['rejected_steps'], 0);
      expect(motion['accepted_steps'], 9);
      expect(
        (motion['accepted_steps'] as int) +
            (motion['uncertain_steps'] as int) +
            (motion['rejected_steps'] as int),
        9,
      );
      final ledger = audit['adaptive_tracking'] as _Row;
      final edges = (ledger['eligibility_gps_edges'] as _Row)['edges'] as List;
      expect(
        edges.first['supported'],
        isFalse,
        reason: 'The first displacement spans earlier stationary fixes',
      );
      expect(edges.skip(1).every((edge) => edge['supported'] == true), isTrue);
      expect(
        ledger['distance_m'],
        closeTo(at(11200)['gps_distance_m'] as num, 1e-9),
      );
      final raw =
          (observations['worker_input'] as _Row)['rawStepIntervals'] as List;
      expect(raw.map((row) => [row['device_source'], row['steps_count']]), [
        ['forestOak_stationary_observational', 5],
        ['forestOak_observational', 2],
        ['forestOak_observational', 3],
        ['forestOak_observational', 4],
      ]);
    },
  );

  // Opt-in application QA characterization. Synthetic counter events test
  // application credit/custody, never hardware shake rejection or gait accuracy.
  final nativeQaOutput = Platform.environment['AETRON_QA_NATIVE_MOTION_OUTPUT'];
  if (nativeQaOutput != null) {
    testWidgets('QA characterizes selected native false-motion credit', (
      tester,
    ) async {
      final results = <_Row>[];
      for (final mode in ['Walking', 'Running']) {
        for (final source in ['native', 'android']) {
          for (final context in [
            'stationary_no_gps',
            'stationary_gps',
            'stationary_gps_warm',
            'genuine_control',
          ]) {
            final offset = context == 'stationary_gps_warm' ? 6000 : 0;
            final hasGps = context.startsWith('stationary_gps');
            final wallStart = tester.binding.clock.now();
            Duration elapsed() =>
                tester.binding.clock.now().difference(wallStart);
            DateTime now() => origin.add(elapsed());
            final entry = <String, dynamic>{
              'id': 'W14-qa-$mode-$source-$context',
              'mode': mode,
              'height_cm': 170.0,
              'gender': 'male',
              'real_steps': true,
              'native_wire': true,
              'events': [
                {'kind': 'start_gps', 'receipt_ms': 0},
                if (!hasGps)
                  {'kind': 'fixture_select_step_fallback', 'receipt_ms': 1},
                for (var ms = 100; ms < offset; ms += 1000)
                  {
                    'kind': 'gps',
                    'receipt_ms': ms,
                    'capture_ms': ms,
                    'speed_ms': 0.0,
                    'lat': 10.0,
                    'lon': 106.0,
                    'hacc_m': 4.0,
                  },
                {
                  'kind': 'sensor_count',
                  'receipt_ms': offset + 10,
                  'capture_ms': offset + 10,
                  'source': source,
                  'raw': 1000,
                  'native_cadence_sps': mode == 'Running' ? 2.8 : 2.0,
                  if (source == 'native') 'native_distance_m': 0.0,
                },
                for (var second = 1; second <= 60; second++) ...[
                  if (hasGps)
                    {
                      'kind': 'gps',
                      'receipt_ms': offset + second * 1000 - 100,
                      'capture_ms': offset + second * 1000 - 100,
                      'speed_ms': 0.0,
                      'lat': 10.0,
                      'lon': 106.0,
                      'hacc_m': 4.0,
                    },
                  {
                    'kind': 'sensor_count',
                    'receipt_ms': offset + second * 1000,
                    'capture_ms': offset + second * 1000,
                    'source': source,
                    'raw':
                        1000 + (second * (mode == 'Running' ? 2.8 : 2)).floor(),
                    'native_cadence_sps': mode == 'Running' ? 2.8 : 2.0,
                    if (source == 'native') 'native_distance_m': second * 1.5,
                  },
                ],
                {'kind': 'stop', 'receipt_ms': offset + 61000},
              ],
            };
            final result = await _replay(
              tester,
              entry,
              origin,
              defaults,
              now,
              elapsed,
            );
            final rows = (result['observations'] as List).cast<_Row>();
            final live = rows.lastWhere((row) => row['kind'] == 'sensor_count');
            final saved = (result['persisted'] as List).last as _Row;
            // Verify the characterization's own transport and canonical fields.
            final offeredSteps = mode == 'Running' ? 168 : 120;
            expect(live['steps'], offeredSteps);
            expect(
              (live['actual_service_update'] as _Row)['source'],
              source == 'native' ? 'iosCoreMotion' : 'androidStepCounter',
            );
            expect(saved['steps'], live['steps']);
            expect(
              (saved['distance_km'] as num) * 1000,
              closeTo((live['distance_m'] as num).toDouble(), 0.001),
            );
            results.add({
              'id': entry['id'],
              'mode': mode,
              'source': source,
              'context': context,
              'evidence_type':
                  'native_adapter_service_record_synthetic_injection',
              'clock_scope':
                  'Native adapter uses ambient receipt clock; Record uses fixture clock. These ordered past captures do not test native future rejection or cadence staleness.',
              'offered_steps': offeredSteps,
              'offered_duration_sec': 60,
              'assigned_ground_truth_steps': context == 'genuine_control'
                  ? offeredSteps
                  : 0,
              'final_live': live,
              'final_saved': saved,
              'false_steps_per_minute': context == 'genuine_control'
                  ? null
                  : live['steps'],
              'synthetic_counter_retention_percent':
                  context == 'genuine_control'
                  ? (live['steps'] as num) / offeredSteps * 100
                  : null,
              'result': result,
            });
          }
        }
      }
      File(
        nativeQaOutput,
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
    });
  }

  final nativeControlsOutput =
      Platform.environment['AETRON_QA_NATIVE_CONTROLS_OUTPUT'];
  {
    testWidgets('QA selected native custody controls', (tester) async {
      if (nativeControlsOutput != null) {
        final outputFile = File(nativeControlsOutput);
        if (outputFile.existsSync()) outputFile.deleteSync();
      }
      final controls = <_Row>[];
      for (final mode in ['Walking', 'Running', 'Cycling']) {
        for (final source in ['native', 'android']) {
          for (final denied in [false, true]) {
            final wallStart = tester.binding.clock.now();
            Duration elapsed() =>
                tester.binding.clock.now().difference(wallStart);
            // Keep the real native adapter and service, with a shared virtual
            // clock so the half-second capture intervals are reproducible.
            final nativeOrigin = origin;
            DateTime now() => nativeOrigin.add(elapsed());

            _Row count(int ms, int raw) => {
              'kind': 'sensor_count',
              'receipt_ms': ms,
              'capture_ms': ms,
              'source': source,
              'raw': raw,
              'native_cadence_sps': mode == 'Running' ? 2.8 : 2.0,
              if (source == 'native') 'native_distance_m': (raw - 1000) * 0.75,
            };
            final entry = <String, dynamic>{
              'id': 'W14-qa-control-$mode-$source-$denied',
              'mode': mode,
              'height_cm': 170.0,
              'gender': 'male',
              'real_steps': true,
              'native_wire': true,
              'native_permission_denied': denied,
              'qa_native_fixture_clock': true,
              'events': [
                {'kind': 'start_gps', 'receipt_ms': 0},
                {'kind': 'fixture_select_step_fallback', 'receipt_ms': 1},
                count(100, 1000),
                count(600, 1001),
                count(1100, 1003),
                count(1600, 1004),
                count(2100, 1006),
                count(2600, 1007),
                {'kind': 'pause', 'receipt_ms': 2700},
                count(2900, 1200),
                {'kind': 'resume', 'receipt_ms': 3100},
                count(3400, 1201),
                count(3900, 1203),
                count(4400, 1204),
                count(4900, 1206),
                count(5400, 1207),
                count(5900, 1209),
                {'kind': 'stop', 'receipt_ms': 6100},
              ],
            };
            final result = await _replay(
              tester,
              entry,
              nativeOrigin,
              defaults,
              now,
              elapsed,
            );
            final observations = (result['observations'] as List).cast<_Row>();
            if (nativeControlsOutput != null) {
              File('$nativeControlsOutput.attempt.json').writeAsStringSync(
                const JsonEncoder.withIndent('  ').convert({
                  'id': entry['id'],
                  'status': 'INCOMPLETE_HARNESS_DIAGNOSTIC',
                  'result': result,
                }),
              );
            }
            _Row at(int ms) =>
                observations.singleWhere((row) => row['receipt_ms'] == ms);
            // Resume's first packet has no native lower capture bound: keep its
            // one count uncertain, then accept the eight well-anchored counts.
            final expected = mode == 'Cycling' || denied ? 0 : 15;
            expect(at(2600)['steps'], expected == 0 ? 0 : 7);
            expect(at(2900)['steps'], at(2700)['steps']);
            expect(at(2900)['distance_m'], at(2700)['distance_m']);
            expect(at(3400)['steps'], expected == 0 ? 0 : 7);
            expect(at(3400)['distance_m'], at(2700)['distance_m']);
            expect(at(5900)['steps'], expected);
            for (final row in observations.where(
              (row) => row['kind'] == 'sensor_count',
            )) {
              expect(
                row['actual_native_capture_us'],
                lessThanOrEqualTo(row['record_receipt_us']),
              );
            }
            expect(at(2600)['distance_m'], expected == 0 ? 0 : greaterThan(0));
            expect(at(5900)['distance_m'], expected == 0 ? 0 : greaterThan(0));
            final saved = (result['persisted'] as List).last as _Row;
            // Owner 2026-12-15: trust native counts; pauses still exclude offsets.
            expect(saved['steps'], expected);
            expect(
              saved['distance_km'],
              (at(6100)['distance_m'] as num) / 1000,
            );
            if (expected == 0) {
              expect(saved['distance_km'], 0);
              expect(result['native_started'], isFalse);
            }
            expect(result['contract_failures'], isEmpty);
            final snapshot =
                (((result['worker_input'] as _Row)['workout']
                            as _Row)['client_research_result_json']
                        as _Row)['audit']
                    as _Row;
            final adaptive = snapshot['adaptive_tracking'] as _Row;
            final motion = snapshot['motion_validation'] as _Row;
            expect(motion['accepted_steps'], expected);
            expect(motion['uncertain_steps'], expected == 0 ? 0 : 1);
            expect(adaptive['steps'], expected);
            if (source == 'native' && expected > 0) {
              // Four native metre edges still fail separate distance guards;
              // count acceptance must not bypass distance authority.
              expect(adaptive['rejected_intervals'], mode == 'Walking' ? 4 : 0);
              expect(adaptive['supported_ms'], greaterThan(0));
            }
            final pausedUs = (adaptive['epochs'] as List)
                .cast<_Row>()
                .fold<int>(
                  0,
                  (sum, epoch) =>
                      sum +
                      (epoch['paused'] == true
                          ? (epoch['end_us'] as int) -
                                (epoch['start_us'] as int)
                          : 0),
                );
            expect(
              adaptive['elapsed_active_ms'],
              lessThanOrEqualTo(
                ((adaptive['end_us'] as int) - pausedUs) ~/ 1000,
              ),
            );
            controls.add({
              'id': entry['id'],
              'clock_scope':
                  'Native adapter, service and Record share the deterministic fixture clock.',
              'evidence_scope':
                  'Synthetic native channel through selected adapter/service/Record; not physical anti-shake.',
              'expected_final_steps': expected,
              'result': result,
            });
          }
        }
      }
      if (nativeControlsOutput != null) {
        File(nativeControlsOutput).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(controls),
        );
      }
    });
  }

  final results = <_Row>[];
  for (final entry in cases) {
    testWidgets(entry['id'] as String, (tester) async {
      final wallStart = tester.binding.clock.now();
      Duration elapsed() => tester.binding.clock.now().difference(wallStart);
      DateTime now() => origin.add(elapsed());
      final timers = <_Row>[];
      final observations = await runZoned(
        () => _replay(tester, entry, origin, defaults, now, elapsed),
        zoneSpecification: ZoneSpecification(
          createPeriodicTimer: (self, parent, zone, interval, callback) {
            final site = StackTrace.current
                .toString()
                .split('\n')
                .firstWhere(
                  (line) =>
                      line.contains('record_providers.dart') ||
                      line.contains('iod_sensor_acquisition_service.dart'),
                  orElse: () => 'other',
                );
            final sequence = timers.length;
            timers.add({
              'registration': sequence,
              'receipt_ms': elapsed().inMilliseconds,
              'interval_ms': interval.inMilliseconds,
              'source': site.trim(),
              'callbacks_ms': <int>[],
            });
            return parent.createPeriodicTimer(zone, interval, (timer) {
              (timers[sequence]['callbacks_ms'] as List<int>).add(
                elapsed().inMilliseconds,
              );
              callback(timer);
            });
          },
        ),
      );
      if (captureControl) {
        final saved = (observations['persisted'] as List).last as _Row;
        final pauseChanges = <(int, bool)>[];
        var wasPaused = false;
        final transitions = (observations['state_transitions'] as List)
            .cast<_Row>();
        for (final row in transitions) {
          if (row['status'] != 'active') continue;
          final isPaused = row['auto_pause'] as bool;
          if (isPaused == wasPaused) continue;
          pauseChanges.add((row['receipt_ms'] as int, isPaused));
          wasPaused = isPaused;
        }
        expect(
          pauseChanges,
          <(int, bool)>[],
          reason: 'Owner removed autonomous pause transitions',
        );
        expect(saved['duration_sec'], entry['expected_elapsed_sec'] ?? 21);
        expect(saved['moving_sec'], entry['expected_moving_sec']);
        expect(saved['steps'], entry['expected_steps']);
        expect(
          saved['distance_km'],
          closeTo(
            (entry['expected_steps'] as int) * 0.754066389702336 / 1000,
            1e-12,
          ),
        );
      }
      if (entry['id'] == 'C03-running-xu') {
        final records = (observations['observations'] as List).cast<_Row>();
        final delivery = records.firstWhere((r) => r['receipt_ms'] == 1990);
        expect(delivery['xu_steps'], 5, reason: 'keep detector evidence');
        expect(delivery['steps'], 0);
        expect(delivery['current_cadence_spm'], 0);
        expect(delivery['step_distance_m'], 0);
        final saved = (observations['persisted'] as List).last as _Row;
        expect(saved['steps'], 0);
        expect(saved['distance_km'], 0);
      }
      results.add({
        'id': entry['id'],
        'mode': entry['mode'],
        'timers': timers,
        ...observations,
      });
      if (contract && strict) {
        expect(observations['contract_failures'], isEmpty);
      }
    });
  }
  tearDownAll(() {
    if (output != null) {
      File(
        output,
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
    }
  });
}

// Fixed 100 Hz synthetic input. The candidates transport identical positive
// intervals from the actual Oak detector. No episode label enters Record.
List<_Row> _captureCases() {
  _Row event(int ms, String kind, [Map<String, Object?> data = const {}]) => {
    'receipt_ms': ms,
    'kind': kind,
    'capture_ms': ms,
    ...data,
  };

  _Row makeCase(
    String id, {
    required bool batch,
    bool withStop = false,
    bool slow = false,
    bool delayQuiet = false,
    bool loseCapture = false,
  }) {
    final detector = ForestOakStepDetector();
    final reports = <(int, int, List<(int, int)>)>[];
    final events = [event(0, 'start_step_only')];
    final endMs = loseCapture ? 14000 : 20530;
    for (var ms = 0; ms <= endMs; ms += 10) {
      final quiet =
          (withStop && ms >= 6000 && ms < 14000) || (slow && ms < 2000);
      final frequency = slow ? 1.55 : 2.0;
      final z =
          9.80665 +
          (quiet ? 0 : 3.2 * math.sin(2 * frequency * math.pi * ms / 1000));
      final count = detector.addSample(ms * 1000, 0, 0, z);
      if (detector.activityEpoch case final epoch?) {
        final delay = delayQuiet && epoch.isQuiet ? 6000 : 0;
        events.add(
          event(ms + 1 + delay, 'oak_activity', {
            'capture_ms': ms,
            'epoch_end_ms': epoch.endUs ~/ 1000,
            'quiet': epoch.isQuiet,
          }),
        );
      }
      final spans = [
        for (final span in detector.movingIntervals) (span.startUs, span.endUs),
      ];
      if (count != 0 || spans.isNotEmpty) reports.add((ms, count, spans));
    }
    final count = detector.finishBout();
    final spans = [
      for (final span in detector.movingIntervals) (span.startUs, span.endUs),
    ];
    if (count != 0 || spans.isNotEmpty) reports.add((endMs, count, spans));

    var observedUs = 0;
    var countTotal = 0;
    for (final (receipt, count, spans) in reports) {
      countTotal += count;
      for (final (start, end) in spans) {
        observedUs += end - start;
      }
      if (batch || spans.isEmpty) {
        events.add(
          event(receipt + 5, 'step_delivery', {
            'capture_ms': receipt,
            'source': 'oak',
            'delta_steps': count,
            'support': spans,
          }),
        );
      } else {
        for (var i = 0; i < spans.length; i++) {
          final until = (spans[i].$2 + 999) ~/ 1000;
          events.add(
            event(until + 5, 'step_delivery', {
              'capture_ms': until,
              'source': 'oak',
              'delta_steps':
                  count ~/ spans.length + (i < count % spans.length ? 1 : 0),
              'support': [spans[i]],
            }),
          );
        }
      }
    }
    events.sort(
      (a, b) => (a['receipt_ms'] as int).compareTo(b['receipt_ms'] as int),
    );
    events.add(event(21550, 'stop'));
    final observedSeconds = observedUs ~/ 1000000;
    if (withStop
        ? (observedSeconds <= 0 || observedSeconds >= 19)
        : observedSeconds < (slow ? 10 : 18)) {
      throw StateError('Synthetic capture support is outside its fixed guard');
    }
    return {
      'id': id,
      'mode': 'Walking',
      'events': events,
      'expected_moving_sec': observedSeconds,
      'expected_steps': countTotal,
      'expected_pause_changes': [
        if (withStop && !delayQuiet) (10000, true),
        if (withStop && !delayQuiet && !loseCapture) (16000, false),
      ],
    };
  }

  return [
    makeCase('capture-control-batch', batch: true),
    makeCase('capture-control-immediate', batch: false),
    makeCase('capture-control-stop-restart', batch: true, withStop: true),
    makeCase('capture-control-stop-immediate', batch: false, withStop: true),
    makeCase('capture-control-slow-batch', batch: true, slow: true),
    makeCase('capture-control-slow-immediate', batch: false, slow: true),
    makeCase(
      'capture-control-delayed-quiet',
      batch: true,
      withStop: true,
      delayQuiet: true,
    ),
    makeCase(
      'capture-control-loss-after-stop',
      batch: true,
      withStop: true,
      loseCapture: true,
    ),
    {
      'id': 'capture-control-gps-seed-after-stop',
      'mode': 'Walking',
      'events': [
        event(0, 'start_gps'),
        event(20, 'fixture_select_step_fallback'),
        for (final end in [1000, 2000, 3000, 4000])
          event(end + 1, 'oak_activity', {
            'capture_ms': end,
            'epoch_end_ms': end,
            'quiet': true,
          }),
        event(4500, 'gps', {'speed_ms': 1.2, 'lat': 10.000015}),
        event(5000, 'stop'),
      ],
      'expected_pause_changes': [(4000, true), (4500, false)],
      'expected_elapsed_sec': 5,
      'expected_moving_sec': 0,
      'expected_steps': 0,
    },
  ];
}

Future<_Row> _replay(
  WidgetTester tester,
  _Row entry,
  DateTime origin,
  _Row defaults,
  DateTime Function() clock,
  Duration Function() elapsed,
) async {
  var wallOffset = Duration.zero;
  DateTime now() => clock().add(wallOffset);
  final isContract = (entry['id'] as String).startsWith('W14-');
  final locations = _Locations();
  final steps = _StepUpdates(entry['synthetic_cadence_spm'] as int?);
  final sensors = entry['real_steps'] == true
      ? _StepTransport(
          rawOak: entry['raw_oak'] == true,
          nativeWire: entry['native_wire'] == true,
          permissionGranted: entry['native_permission_denied'] != true,
          now: entry['qa_native_fixture_clock'] == true ? now : null,
        )
      : null;
  final remote = _NoRemote();
  final repository = _Sessions();
  final rawGps = <LocalGPSPoint>[];
  final rawSteps = <LocalStepInterval>[];
  final iod = _ReplayMotionSensors(
    now: now,
    nativeChannel: NativeSensorPlatformChannel(isAndroidOverride: false),
  );
  final coordinator = _HealthProbe(
    rawTracking: remote,
    workoutRemote: remote,
    processingRemote: remote,
    currentUserId: () => null,
    snapshotClock: now,
    persistGps: (point) async => rawGps.add(point),
    persistStep: (interval) async => rawSteps.add(interval),
  );
  final container = ProviderContainer(
    overrides: [
      if (entry['december_gps'] == true)
        gpsSmoothingFactoryProvider.overrideWithValue(
          (activity) => GpsSmoothingService.forActivity(
            activity,
            useDecemberBaseline: true,
          ),
        ),
      currentUserIdProvider.overrideWith((ref) => null),
      metricUnitsPreferenceProvider.overrideWith((ref) => true),
      workoutRepositoryProvider.overrideWithValue(repository),
      workoutRecordingCoordinatorProvider.overrideWithValue(coordinator),
      locationTrackingServiceProvider.overrideWithValue(locations),
      stepTrackingServiceProvider.overrideWithValue(sensors?.service ?? steps),
      workoutRecordingClockProvider.overrideWithValue((
        now: now,
        stopwatch: entry['qa_native_real_clock'] == true
            ? Stopwatch.new
            : tester.binding.clock.stopwatch,
      )),
      iodAcquisitionServiceProvider.overrideWithValue(iod),
      iodStorageProvider.overrideWithValue(_IodMemory()),
    ],
  );
  final events = (entry['events'] as List).cast<_Row>();
  final activity = entry['mode'] as String;
  final observed = <_Row>[];
  final transitions = <_Row>[];
  final contractFailures = <_Row>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const pressure = '$_sensorChannel/barometer';
  final channels = [
    const MethodChannel('$_sensorChannel/method'),
    for (final channel in [
      'user_accel',
      'magnetometer',
      'gyroscope',
      'barometer',
    ])
      MethodChannel('$_sensorChannel/$channel'),
  ];
  for (final channel in channels) {
    messenger.setMockMethodCallHandler(channel, (_) async => null);
  }

  final listener = container.listen(workoutSessionProvider, (
    previous,
    current,
  ) {
    if (previous?.status != current.status ||
        previous?.recordingSource != current.recordingSource ||
        previous?.isGpsSignalWeak != current.isGpsSignalWeak) {
      transitions.add({
        'receipt_ms': elapsed().inMilliseconds,
        'status': current.status.name,
        'source': current.recordingSource,
        'auto_pause': false,
        'gps_weak': current.isGpsSignalWeak,
        'moving_sec': current.movingTimeSeconds,
      });
    }
  });
  final notifier = container.read(workoutSessionProvider.notifier);
  if (entry['height_cm'] case final double height) {
    notifier.setUserProfile(
      heightCm: height,
      gender: entry['gender'] as String?,
    );
  }
  DateTime stamp(int ms) => origin.add(Duration(milliseconds: ms));
  int? pressureCaptureMs;

  try {
    for (final event in events) {
      final receipt = event['receipt_ms'] as int;
      if (entry['qa_native_real_clock'] == true) {
        final advance = Duration(milliseconds: receipt) - elapsed();
        if (advance > Duration.zero) {
          await tester.runAsync(() => Future<void>.delayed(advance));
        }
      }
      await tester.pump(Duration(milliseconds: receipt) - elapsed());
      if (entry['synthetic_motion'] == true) {
        iod.feedThrough(origin, receipt);
      }
      final kind = event['kind'] as String;
      final capture = event['capture_ms'] as int?;
      DateTime? nativePacketCapture;
      final stateBefore = container.read(workoutSessionProvider);
      final routeBefore = stateBefore.routePoints.length;
      final recoveryBefore = coordinator.recoveries;
      final rawBefore = rawGps.length;
      Future<void> completeLifecycle(Future<void> operation) async {
        var completed = false;
        final settled = operation.whenComplete(() => completed = true);
        for (var turn = 0; turn < 8 && !completed; turn++) {
          await tester.pump(Duration.zero);
          if (!completed) {
            // Let a completed cancellation from the Dart root zone deliver
            // its continuation while the fixture clock remains fixed.
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
          }
        }
        expect(
          completed,
          isTrue,
          reason:
              '${entry['id']} $kind did not settle at $receipt ms; '
              'Record state: ${container.read(workoutSessionProvider).status}, '
              'saved writes: ${repository.saved.length}',
        );
        await settled;
      }

      switch (kind) {
        case 'start_step_only':
        case 'start_gps':
        case 'start':
          locations.failStartup = kind == 'start_step_only';
          notifier.startWorkout(
            activity,
            startupGpsLock: event['startup_lock'] == true
                ? _position(event, defaults, stamp(capture!))
                : null,
          );
          await tester.pump(Duration.zero);
          if (sensors?.nativeWire == true &&
              activity != 'Cycling' &&
              entry['native_permission_denied'] != true) {
            for (var turn = 0; turn < 20 && !sensors!.nativeStarted; turn++) {
              await tester.pump(Duration.zero);
            }
            expect(
              sensors!.nativeStarted,
              isTrue,
              reason: 'native stream must start before packet injection',
            );
          }
          if (sensors == null) {
            expect(steps.events.hasListener, activity != 'Cycling');
          } else {
            sensors.feedOak(origin, from: 0, through: 0);
            await tester.pump(Duration.zero);
          }
          expect(locations.fixes.hasListener, !locations.failStartup);
        case 'sensor_count':
          nativePacketCapture = entry['qa_native_real_clock'] == true
              ? DateTime.now().toUtc()
              : stamp(capture!);
          sensors!.publishCount(
            event['raw'] as int,
            nativePacketCapture,
            now(),
            source: event['source'] == null
                ? StepSensorSource.mock
                : _stepSource(event['source']),
            cadence: (event['native_cadence_sps'] as num?)?.toDouble(),
            distance: (event['native_distance_m'] as num?)?.toDouble(),
          );
        case 'oak_batch':
          sensors!.feedOak(origin, from: 1, through: 675);
        case 'oak_handoff':
          sensors!.raw.addError(StateError('fixture IMU handoff'));
          for (var turn = 0; turn < 8 && !sensors.os.isStreaming; turn++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(Duration.zero);
          }
          expect(sensors.os.isStreaming, isTrue);
        case 'fixture_select_step_fallback':
          notifier.replayEnvironmentEvent(
            const ClassifierEvent(
              TrackingEnvironment.indoor,
              'fixture conditional fallback',
              confidence: 1,
              fallbackSuggested: true,
            ),
          );
        case 'step_delivery':
          expect(steps.events.hasListener, isTrue);
          steps.deliver(
            event['delta_steps'] as int,
            stamp(capture!),
            _stepSource(event['source']),
            motionIntervals: _motionSupport(event['support'], origin),
            observedXuSteps: event['observed_xu_steps'] as int? ?? 0,
            nativeDistanceMeters: (event['native_distance_m'] as num?)
                ?.toDouble(),
            nativeStartedAt: event['native_start_ms'] is int
                ? stamp(event['native_start_ms'] as int)
                : null,
          );
        case 'oak_activity':
          steps.deliver(
            0,
            stamp(capture!),
            StepSensorSource.forestOak,
            oakActivity: (
              end: stamp(event['epoch_end_ms'] as int),
              isQuiet: event['quiet'] as bool,
            ),
          );
        case 'step_dto':
          steps.forwardDto(
            event['active'] as int,
            event['delta_steps'] as int,
            capture == null ? null : stamp(capture),
            now(),
            _stepSource(event['source']),
          );
        case 'unowned_step_signal':
          expect(steps.events.hasListener, isFalse);
          steps.deliver(5, now(), StepSensorSource.forestOak);
        case 'wall_offset':
          wallOffset = Duration(milliseconds: event['wall_offset_ms'] as int);
        case 'plugin_cumulative':
          expect(steps.events.hasListener, isTrue);
          steps.plugin(event['count'] as int, stamp(capture!));
        case 'gps':
          if (stateBefore.status == RecordingState.paused) {
            expect(locations.fixes.hasListener, isFalse);
            locations.fixes.add(_position(event, defaults, stamp(capture!)));
            break;
          }
          for (var turn = 0; turn < 8 && !locations.fixes.hasListener; turn++) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(Duration.zero);
          }
          expect(
            locations.fixes.hasListener,
            isTrue,
            reason: 'GPS service did not resubscribe before $receipt ms',
          );
          locations.fixes.add(_position(event, defaults, stamp(capture!)));
        case 'gps_stream_error':
          final currentStarts = locations.starts;
          locations.fixes.addError(StateError('fixture GPS stream error'));
          for (
            var turn = 0;
            turn < 8 && locations.starts == currentStarts;
            turn++
          ) {
            await tester.runAsync(() => Future<void>.delayed(Duration.zero));
            await tester.pump(Duration.zero);
          }
          await tester.pump(Duration.zero);
          expect(locations.starts, currentStarts + 1);
          expect(locations.fixes.hasListener, isTrue);
        case 'pressure':
          final hpa = (event['hpa'] as num?)?.toDouble() ?? double.nan;
          if (hpa.isFinite) pressureCaptureMs = capture;
          await messenger.handlePlatformMessage(
            pressure,
            const StandardMethodCodec().encodeSuccessEnvelope([
              hpa,
              stamp(capture!).microsecondsSinceEpoch.toDouble(),
            ]),
            (_) {},
          );
        case 'magnetic':
          await messenger.handlePlatformMessage(
            '$_sensorChannel/magnetometer',
            const StandardMethodCodec().encodeSuccessEnvelope([
              (event['magnitude'] as num).toDouble(),
              0.0,
              0.0,
              stamp(capture!).microsecondsSinceEpoch.toDouble(),
            ]),
            (_) {},
          );
        case 'pause':
        case 'stop':
          if (event['future_capture_ms'] case final int futureCapture) {
            locations.beforeStop = () {
              expect(
                container.read(workoutSessionProvider).status,
                RecordingState.paused,
              );
              expect(locations.fixes.hasListener, isTrue);
              locations.fixes.add(
                _position(event, defaults, stamp(futureCapture)),
              );
            };
          }
          if (event['flush_returns_steps'] case final int pending) {
            steps.flush = () => steps.deliver(
              pending,
              stamp(event['flush_capture_ms'] as int),
              StepSensorSource.forestOak,
              motionIntervals: _motionSupport(event['flush_support'], origin),
            );
          }
          final done = kind == 'pause'
              ? notifier.pauseWorkout()
              : notifier.stopWorkout();
          await completeLifecycle(done);
        case 'resume':
          final done = notifier.resumeWorkout();
          await completeLifecycle(done);
        case 'checkpoint':
        case 'batch_pending':
          break;
        default:
          fail('Unregistered event $kind');
      }
      await tester.pump(Duration.zero);
      final state = container.read(workoutSessionProvider);
      if (sensors != null) {
        final exactCount = event['expect_steps'] as int?;
        if (exactCount != null) expect(state.stepCount, exactCount);
        if (event['expect_positive_steps'] == true) {
          expect(state.stepCount, isPositive);
          sensors.handoffSteps = state.stepCount;
        }
        if (event['plus_handoff_steps'] case final int extra) {
          expect(state.stepCount, sensors.handoffSteps + extra);
        }
        if (event['expect_moving'] case final int seconds) {
          expect(state.movingTimeSeconds, seconds);
        }
      }
      final iodState = container.read(iodControllerProvider);
      final snapshot = iodState.latestSnapshot;
      if (kind == 'start_step_only') {
        expect(state.recordingSource, 'unavailable');
        expect(state.environmentHint, 'detecting');
      }
      if (kind == 'gps' && stateBefore.status == RecordingState.active) {
        expect(rawGps.last.timestamp, stamp(capture!));
      }
      if (activity == 'Cycling') {
        expect(state.stepCount, 0);
        expect(state.recordingSource, isNot('step_fallback'));
      }
      if (kind == 'stop') {
        if (entry['id'] == 'C02-manual-pause') {
          final audit =
              jsonDecode(repository.saved.last.routeMatchMetricsJson) as _Row;
          final motion = audit['motion_validation'] as _Row;
          expect(stateBefore.stepCount, 27);
          expect(
            rawSteps.fold<int>(0, (sum, row) => sum + row.stepsCount),
            32,
            reason: 'The 4 pre-resume steps stay excluded',
          );
          expect(rawSteps.map((row) => row.stepsCount), [20, 7, 3, 2]);
          expect(motion['uncertain_steps'], 3);
          expect(motion['rejected_steps'], 0);
          expect(motion['accepted_steps'], 29);
          expect(
            state.stepCount,
            29,
            reason:
                'Owner 2026-12-15: Stop flush adds 2 anchored counts; keep 3 resume counts uncertain',
          );
        }
        expect(state.status, RecordingState.finished);
        expect(repository.saved, isNotEmpty);
        if (isContract) {
          expect(repository.saved.last.distanceKm, state.distanceMeters / 1000);
          expect(repository.saved.last.steps, state.stepCount);
          expect(repository.saved.last.movingTimeSec, state.movingTimeSeconds);
        }
        if ((entry['id'] as String).startsWith('W11-')) {
          expect(state.stepCount, 40);
          final measured = entry['synthetic_cadence_spm'] != null;
          expect(state.adaptiveStepCount, measured ? 40 : 0);
          final frequencyHz = measured ? 2.0 : 1.8835808833567846;
          final expectedStepM =
              1.75 * (0.13276343484996747 * frequencyHz + 0.02165970371270505) +
              0.27545807799439775;
          expect(state.stepDistanceMeters, closeTo(40 * expectedStepM, 1e-10));
          expect(repository.saved.last.distanceKm, state.distanceMeters / 1000);
        }
      }
      final distanceDelta = state.distanceMeters - stateBefore.distanceMeters;
      final stepDelta = state.stepCount - stateBefore.stepCount;
      final movingDelta =
          state.movingTimeSeconds - stateBefore.movingTimeSeconds;
      final gpsDelta = state.gpsDistanceMeters - stateBefore.gpsDistanceMeters;
      if (isContract) {
        expect(
          state.movingTimeSeconds,
          inInclusiveRange(0, state.durationSeconds),
        );
        expect(state.distanceMeters, isNonNegative);
        if (activity == 'Cycling') expect(state.stepDistanceMeters, 0);
        final check = event['oracle'];
        final met = switch (check) {
          'gps-positive' => gpsDelta > 0,
          'reseed' => distanceDelta == 0 && state.recordingSource == 'gps',
          'gps-unchanged' =>
            gpsDelta == 0 && state.routePoints.length == routeBefore,
          'future-while-recovering' =>
            coordinator.recoveries == recoveryBefore &&
                gpsDelta == 0 &&
                state.recordingSource == stateBefore.recordingSource &&
                state.currentLatLng == stateBefore.currentLatLng &&
                rawGps.length == rawBefore + 1 &&
                rawGps.last.deviceSource ==
                    'geolocator_position_stream_recovery_future_at_receipt',
          'real-recovery' =>
            coordinator.recoveries == recoveryBefore + 1 &&
                state.currentLatLng?.latitude == event['lat'],
          'paused-future' =>
            state.currentLatLng == stateBefore.currentLatLng &&
                coordinator.recoveries == recoveryBefore &&
                rawGps.length == rawBefore &&
                gpsDelta == 0,
          'no-edge' => distanceDelta == 0,
          'step-unchanged' => stepDelta == 0 && distanceDelta == 0,
          // Keep the original seven-count frontier for Xu observations.
          'exact-seven' when event['source'] == 'xu' =>
            state.xuDetectedSteps == 7 &&
                state.stepCount == 0 &&
                state.stepDistanceMeters == 0 &&
                rawSteps.every(
                  (step) => step.deviceSource == xuRunningObservationSource,
                ) &&
                rawSteps.fold(0, (sum, step) => sum + step.stepsCount) == 7,
          'exact-seven' => state.stepCount == 7,
          'unknown-motion' => movingDelta == 0,
          // The 2 s Oak epoch is the only supported moving time. The
          // terminal capture belongs to the earlier plugin epoch at receipt.
          'terminal-overlap' =>
            movingDelta == 0 &&
                state.movingTimeSeconds == 2 &&
                stepDelta == 3 &&
                state.routePoints.isEmpty &&
                state.currentLatLng == null,
          'terminal-supported' =>
            movingDelta == 1 &&
                stepDelta == 3 &&
                state.routePoints.isEmpty &&
                state.currentLatLng == null,
          null => true,
          _ => throw StateError('Unknown WP-14 contract: $check'),
        };
        if (!met) {
          contractFailures.add({
            'receipt_ms': receipt,
            'check': check,
            'gps_delta_m': gpsDelta,
            'distance_delta_m': distanceDelta,
            'step_delta': stepDelta,
            'total_steps': state.stepCount,
            'moving_delta_s': movingDelta,
            'source': state.recordingSource,
            'recovery_count': coordinator.recoveries,
            'raw_gps': rawGps.length,
          });
        }
      }
      observed.add({
        'receipt_ms': receipt,
        'capture_ms': capture,
        if ((entry['qa_native_real_clock'] == true ||
                entry['qa_native_fixture_clock'] == true) &&
            nativePacketCapture != null)
          'actual_native_capture_us': nativePacketCapture
              .difference(origin)
              .inMicroseconds,
        if (entry['qa_native_real_clock'] == true ||
            entry['qa_native_fixture_clock'] == true)
          'record_receipt_us': now().difference(origin).inMicroseconds,
        'kind': kind,
        'source': state.recordingSource,
        'environment': state.environmentHint,
        'iod_model': container
            .read(iodControllerProvider)
            .currentPrediction
            .modelVersion,
        'status': state.status.name,
        'auto_pause': false,
        'gps_weak': state.isGpsSignalWeak,
        'duration_sec': state.durationSeconds,
        'moving_sec': state.movingTimeSeconds,
        'steps': state.stepCount,
        'oak_steps': state.forestOakDetectedSteps,
        'xu_steps': state.xuDetectedSteps,
        'available_cadence':
            sensors?.service.isCadenceAvailable ?? steps.isCadenceAvailable,
        'current_cadence_spm': state.currentCadenceSpm,
        'step_distance_m': state.stepDistanceMeters,
        'adaptive_steps': state.adaptiveStepCount,
        'speed_kmh': state.speedKmh,
        'distance_m': state.distanceMeters,
        'kcal': state.caloriesBurned,
        'raw_gps': rawGps.length,
        'raw_steps': rawSteps.fold<int>(0, (sum, row) => sum + row.stepsCount),
        'current_lat': _jsonNumber(state.currentLatLng?.latitude),
        'smoothed_lat': state.smoothedCurrentLatLng?.latitude,
        'smoothed_lon': state.smoothedCurrentLatLng?.longitude,
        'route_points_in_state': state.routePoints.length,
        if (Platform.environment['AETRON_PREFIELD_TRACE'] == 'true') ...{
          'stationary_by_gps': state.isStationaryByGps,
        },
        'iod_snapshot_receipt_ms': snapshot?.timestamp
            .difference(origin)
            .inMilliseconds,
        'iod_has_gps': snapshot?.hasGpsFix,
        'iod_lat': snapshot?.latitude,
        'iod_speed': _jsonNumber(snapshot?.speed),
        'iod_pressure_hpa': snapshot?.pressureHpa,
        'iod_pressure_sensor_ms': snapshot?.lastValidPressureSensorTime
            ?.difference(origin)
            .inMilliseconds,
        'iod_pressure_receipt_ms': snapshot?.lastValidPressureReceivedAt
            ?.difference(origin)
            .inMilliseconds,
        'avg_cadence_spm': state.avgCadenceSpm,
        'last_valid_pressure_capture_age_ms': pressureCaptureMs == null
            ? null
            : receipt - pressureCaptureMs,
        if (isContract) ...{
          'gps_distance_m': state.gpsDistanceMeters,
          'gps_delta_m': gpsDelta,
          'step_delta': stepDelta,
          'distance_delta_m': distanceDelta,
          'moving_delta_s': movingDelta,
          'stationary_by_gps': state.isStationaryByGps,
          'has_geographic_position': state.currentLatLng != null,
          'oracle': event['oracle'],
          if ((entry['id'] as String).startsWith('W14-future-')) ...{
            'recovery_count': coordinator.recoveries,
            'last_raw_source': rawGps.lastOrNull?.deviceSource,
            'position_changed':
                state.currentLatLng != stateBefore.currentLatLng,
          },
          'offered_active_steps': event['active'],
          'offered_steps': event['delta_steps'],
          'offered_step_source': event['source'],
          'wall_offset_ms': wallOffset.inMilliseconds,
          if (sensors != null) ...{
            'actual_service_update': sensors.lastUpdate,
            'offered_hardware_count': event['raw'],
          },
        },
      });
    }
    if (entry['id'] == 'C03-running-xu') {
      final xu = rawSteps.singleWhere(
        (row) => row.deviceSource == xuRunningObservationSource,
      );
      expect(xu.stepsCount, 5);
    }
    return {
      if (entry['qa_native_real_clock'] == true ||
          entry['qa_native_fixture_clock'] == true)
        'native_started': sensors?.nativeStarted,
      if ((sensors == null || entry['native_wire'] == true) &&
          (isContract ||
              (entry['id'] as String).startsWith('W05-') ||
              (entry['id'] as String).startsWith('quality-') ||
              entry['id'] == 'running-native-with-xu-observations'))
        'worker_input': _workerInput(
          repository.saved.last,
          rawGps,
          isContract || entry['id'] == 'running-native-with-xu-observations'
              ? rawSteps
              : const [],
        ),
      if (isContract) 'contract_failures': contractFailures,
      'observations': observed,
      'state_transitions': transitions,
      'raw_positions': [
        for (final point in rawGps)
          {
            'capture_ms': point.timestamp.difference(origin).inMilliseconds,
            'latitude': point.latitude,
            'speed': point.speed,
            'accuracy': point.accuracy,
            'lane': point.deviceSource,
          },
      ],
      'persisted': [
        for (final row in repository.saved)
          {
            'is_checkpoint':
                (jsonDecode(row.routeMatchMetricsJson)
                    as Map)['recording_checkpoint'] ==
                true,
            'distance_km': row.distanceKm,
            'duration_sec': row.durationSec,
            'moving_sec': row.movingTimeSec,
            'steps': row.steps,
            'calories': row.caloriesKcal,
          },
      ],
    };
  } finally {
    listener.close();
    container.dispose();
    iod.dispose();
    if (sensors != null) sensors.dispose();
    final closing = Future.wait([
      locations.fixes.close(),
      steps.events.close(),
    ]);
    await tester.pump(Duration.zero);
    await closing;
    sensors?.unregisterChannels();
    for (final channel in channels) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  }
}

// Explicit 20 Hz synthetic corroboration for positive distance/source controls.
// Historical counter-only fixtures keep their original lack of motion evidence.
class _ReplayMotionSensors extends IodSensorAcquisitionService {
  _ReplayMotionSensors({required super.now, required super.nativeChannel});
  final _motion = StreamController<MotionSensorObservation>.broadcast(
    sync: true,
  );
  int _nextMs = 0;
  @override
  Stream<MotionSensorObservation> get motionStream => _motion.stream;

  void feedThrough(DateTime origin, int throughMs) {
    for (; _nextMs <= throughMs; _nextMs += 50) {
      _motion.add((
        kind: MotionSensorKind.acceleration,
        timestamp: origin.add(Duration(milliseconds: _nextMs)),
        magnitude: 1.5 + math.sin(4 * math.pi * _nextMs / 1000),
      ));
    }
  }

  @override
  void dispose() {
    unawaited(_motion.close());
    super.dispose();
  }
}

class _StepTransport {
  final os = _CaptureStepAdapter();
  final raw = StreamController<AccelerometerEvent>.broadcast(sync: true);
  late final StepTrackingService service;
  late final StreamSubscription<WorkoutStepUpdate> _sub;
  final bool rawOak;
  final bool nativeWire;
  bool nativeStarted = false;
  bool nativeCancelled = false;
  int handoffSteps = 0;
  _Row? lastUpdate;

  _StepTransport({
    required this.rawOak,
    this.nativeWire = false,
    bool permissionGranted = true,
    DateTime Function()? now,
  }) {
    if (nativeWire) {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permissions/methods'),
        (call) async => call.method == 'requestPermissions'
            ? {
                for (final id in call.arguments as List)
                  id: permissionGranted ? 1 : 0,
              }
            : permissionGranted
            ? 1
            : 0,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.aetron.app/step_sensor'),
        (call) async {
          if (call.method == 'startTracking') nativeStarted = true;
          return switch (call.method) {
            'checkStatus' => {
              'isAvailable': true,
              'hasPermission': permissionGranted,
              'isCadenceAvailable': true,
              'isDistanceAvailable': true,
            },
            'startTracking' || 'stopTracking' => true,
            _ => null,
          };
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.aetron.app/step_sensor_events'),
        (call) async {
          if (call.method == 'cancel') nativeCancelled = true;
          return null;
        },
      );
    }
    service = StepTrackingService(
      adapter: nativeWire ? NativeStepSensorAdapter(now: now) : os,
      now: now,
      researchAdapter: rawOak
          ? ResearchWalkingStepSensorAdapter(
              fallback: os,
              rawStream: () => raw.stream,
            )
          : null,
    );
    _sub = service.updateStream.listen((update) {
      lastUpdate = {
        'active_steps': update.activeSessionSteps,
        'source': update.source.name,
        'delta_steps': update.deltaSteps,
        'support_us': update.motionIntervals.fold<int>(
          0,
          (sum, interval) =>
              sum + interval.end.difference(interval.start).inMicroseconds,
        ),
      };
    });
  }

  void publishCount(
    int count,
    DateTime capture,
    DateTime receipt, {
    StepSensorSource source = StepSensorSource.mock,
    double? cadence,
    double? distance,
  }) {
    if (nativeWire) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            'com.aetron.app/step_sensor_events',
            const StandardMethodCodec().encodeSuccessEnvelope({
              'rawSteps': count,
              'timestampMs': capture.millisecondsSinceEpoch,
              'source': source.name,
              if (source == StepSensorSource.iosCoreMotion)
                'nativeCadenceSps': cadence,
              'distance': ?distance,
            }),
            (_) {},
          );
      return;
    }
    os.samples.add(
      StepSensorSample(
        rawSteps: count,
        timestamp: capture,
        capturedAt: capture,
        receivedTimestamp: receipt,
        source: source,
      ),
    );
  }

  void feedOak(DateTime origin, {required int from, required int through}) {
    if (!rawOak) return;
    for (var i = from; i <= through; i++) {
      raw.add(
        AccelerometerEvent(
          0,
          0,
          9.80665 + 3.2 * math.sin(4 * math.pi * i / 100),
          origin.add(Duration(milliseconds: i * 10)),
        ),
      );
    }
  }

  void dispose() {
    unawaited(_sub.cancel());
    service.dispose();
    unawaited(raw.close());
    if (nativeWire) os.dispose();
  }

  void unregisterChannels() {
    if (nativeWire) {
      if (nativeStarted) {
        expect(
          nativeCancelled,
          isTrue,
          reason:
              'native cancellation must drain before removing platform mocks',
        );
      }
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.aetron.app/step_sensor'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('com.aetron.app/step_sensor_events'),
        null,
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permissions/methods'),
        null,
      );
    }
  }
}

class _CaptureStepAdapter extends MockStepSensorAdapter {
  final samples = StreamController<StepSensorSample>.broadcast(sync: true);

  @override
  Stream<StepSensorSample> get sampleStream => samples.stream;

  @override
  void dispose() {
    unawaited(samples.close());
    super.dispose();
  }
}

StepSensorSource _stepSource(Object? source) => switch (source) {
  'xu' => StepSensorSource.xuRunning,
  'native' => StepSensorSource.iosCoreMotion,
  'android' => StepSensorSource.androidStepCounter,
  'plugin' => StepSensorSource.pedometerPlugin,
  _ => StepSensorSource.forestOak,
};

List<StepMotionInterval> _motionSupport(Object? input, DateTime origin) => [
  for (final interval in (input as List? ?? const []))
    switch (interval) {
      (final int start, final int end) => (
        start: origin.add(Duration(microseconds: start)),
        end: origin.add(Duration(microseconds: end)),
      ),
      [final int start, final int end] => (
        start: origin.add(Duration(microseconds: start)),
        end: origin.add(Duration(microseconds: end)),
      ),
      _ => throw StateError('Invalid timed support'),
    },
];

_Row _workerInput(
  WorkoutSession session,
  List<LocalGPSPoint> rawGps,
  List<LocalStepInterval> steps,
) {
  final claim = WorkoutRemoteDataSource.buildResearchResult(session)!;
  return {
    'workout': {
      'id': session.id,
      'user_id': session.userId,
      'activity_type': session.activityType,
      'mode': session.mode,
      'started_at': session.startedAt.toIso8601String(),
      'ended_at': session.endedAt.toIso8601String(),
      'duration_sec': session.durationSec,
      'moving_time_sec': session.movingTimeSec,
      'distance_km': session.distanceKm,
      'avg_speed_kmh': session.avgSpeedKmh,
      'calories_kcal': session.caloriesKcal,
      'steps': session.steps,
      'client_research_result_json': claim,
      'filtered_route_json': claim['filtered_route'],
    },
    'rawGpsPoints': [
      for (final point in rawGps)
        {
          'timestamp': point.timestamp.toIso8601String(),
          'latitude': point.latitude,
          'longitude': point.longitude,
          'altitude': point.altitude,
          'speed': point.speed,
          'accuracy': point.accuracy,
          'heading': point.heading,
          'device_source': point.deviceSource,
        },
    ],
    'rawStepIntervals': [
      for (final step in steps)
        {
          'interval_start': step.intervalStart.toIso8601String(),
          'interval_end': step.intervalEnd.toIso8601String(),
          'steps_count': step.stepsCount,
          'device_source': step.deviceSource,
        },
    ],
    'userProfile': null,
  };
}

Position _position(_Row row, _Row defaults, DateTime timestamp) {
  final omitted = row['omit_fields'] as List? ?? const [];
  double value(String key) {
    final data = row[key] ?? defaults[key];
    return omitted.contains(key) || data == 'NaN'
        ? double.nan
        : (data as num).toDouble();
  }

  return Position(
    latitude: value('lat'),
    longitude: value('lon'),
    timestamp: timestamp,
    accuracy: value('hacc_m'),
    altitude: value('altitude_m'),
    altitudeAccuracy: value('vacc_m'),
    heading: value('course_deg'),
    headingAccuracy: value('course_accuracy_deg'),
    speed: value('speed_ms'),
    speedAccuracy: value('speed_accuracy_ms'),
  );
}

Object? _jsonNumber(double? x) => x == null || x.isFinite ? x : x.toString();

class _Locations implements LocationTrackingService {
  final fixes = StreamController<Position>.broadcast(sync: true);
  bool failStartup = false;
  int starts = 0;
  void Function()? beforeStop;

  @override
  Future<void> startTracking(String activityType) async {
    if (failStartup) throw StateError('fixture step-only startup');
    starts++;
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
  void stopTracking() {
    final callback = beforeStop;
    beforeStop = null;
    callback?.call();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _HealthProbe extends WorkoutRecordingCoordinator {
  _HealthProbe({
    required super.rawTracking,
    required super.workoutRemote,
    required super.processingRemote,
    required super.currentUserId,
    required super.snapshotClock,
    required super.persistGps,
    required super.persistStep,
  });

  int recoveries = 0;

  @override
  Future<void> logProcessingEvent({
    required String workoutId,
    required String eventType,
    required String message,
    required Map<String, dynamic> payload,
    String logLevel = 'info',
  }) async {
    if (eventType == 'gps_recovery_succeeded') recoveries++;
  }
}

class _StepUpdates implements StepTrackingService {
  _StepUpdates(this.syntheticSpm);

  final int? syntheticSpm;
  bool _observedUpdate = false;
  final events = StreamController<WorkoutStepUpdate>.broadcast(sync: true);
  int _active = 0;
  int _total = 0;
  int? _pluginBase;
  DateTime? _pluginCapture;
  bool _paused = false;
  void Function()? flush;

  void deliver(
    int delta,
    DateTime capture,
    StepSensorSource source, {
    List<StepMotionInterval> motionIntervals = const [],
    int observedXuSteps = 0,
    double? nativeDistanceMeters,
    DateTime? nativeStartedAt,
    OakActivityEpoch? oakActivity,
  }) {
    _observedUpdate = true;
    _total += delta;
    if (!_paused) _active += delta;
    events.add(
      WorkoutStepUpdate(
        totalSessionSteps: _total,
        activeSessionSteps: _active,
        deltaSteps: _paused ? 0 : delta,
        currentCadenceSpm: isCadenceAvailable ? syntheticSpm! : 0,
        avgCadenceSpm: 0,
        timestamp: capture,
        capturedAt: source == StepSensorSource.pedometerPlugin ? null : capture,
        isPaused: _paused,
        source: source,
        motionIntervals: motionIntervals,
        isCadenceAvailable: isCadenceAvailable,
        observedXuSteps: observedXuSteps,
        oakActivity: oakActivity,
        nativeDistanceDeltaMeters: nativeDistanceMeters,
        nativeDistanceStartedAt: nativeStartedAt,
      ),
    );
  }

  void plugin(int count, DateTime capture) {
    final lastCapture = _pluginCapture;
    if (lastCapture != null && !capture.isAfter(lastCapture)) return;
    final previous = _pluginBase ?? count;
    _pluginBase = count;
    _pluginCapture = capture;
    deliver(
      count >= previous ? count - previous : 0,
      capture,
      StepSensorSource.pedometerPlugin,
    );
  }

  void forwardDto(
    int active,
    int delta,
    DateTime? capture,
    DateTime receipt,
    StepSensorSource source,
  ) {
    _total = _active = active;
    events.add(
      WorkoutStepUpdate(
        totalSessionSteps: active,
        activeSessionSteps: active,
        deltaSteps: delta,
        currentCadenceSpm: 0,
        avgCadenceSpm: 0,
        timestamp: capture ?? receipt,
        capturedAt: capture,
        source: source,
        isPaused: _paused,
      ),
    );
  }

  @override
  bool get isCadenceAvailable =>
      _observedUpdate && !_paused && syntheticSpm != null;

  @override
  Stream<WorkoutStepUpdate> get updateStream => events.stream;

  @override
  Future<void> startTracking({
    String? activityType,
    bool useResearchImu = false,
  }) async {}

  @override
  void pauseTracking([DateTime? timestamp]) => _paused = true;

  @override
  void resumeTracking([DateTime? timestamp]) => _paused = false;

  @override
  Future<void>? flushPendingWalkingSteps() {
    final action = flush;
    flush = null;
    if (action == null) return null;
    action();
    return Future<void>.value();
  }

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

class _IodMemory extends IodExperimentStorage {
  @override
  Future<void> appendRecord(IodRecordEntry entry) async {}
}

class _Sessions implements WorkoutRepository {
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

final _canonicalRecordFixtures = <_Row>[];
void _writeCanonicalRecordFixture(_Row worker) {
  final output = Platform.environment['AETRON_CANONICAL_RECORD_OUTPUT'];
  if (output == null) return;
  final workout = worker['workout'] as _Row;
  final claim = workout['client_research_result_json'] as _Row;
  _canonicalRecordFixtures.add({
    ...worker,
    'expected_snapshot': (claim['audit'] as _Row)['adaptive_tracking'],
  });
  File(output).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(_canonicalRecordFixtures)}\n',
  );
}
