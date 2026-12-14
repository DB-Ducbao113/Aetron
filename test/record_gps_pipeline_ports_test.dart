import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_filter_algorithm.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_credit.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evaluator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/workout_tracking_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final start = DateTime.utc(2026, 12, 11);
  DateTime at(int milliseconds) =>
      start.add(Duration(milliseconds: milliseconds));
  Position fix(int milliseconds, {double latitude = 10}) => Position(
    latitude: latitude,
    longitude: 106,
    timestamp: at(milliseconds),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 1,
    speedAccuracy: 1,
  );

  RecordGpsCreditRequest creditRequest({
    required Position position,
    bool breakRoute = false,
    bool recovering = false,
    bool usesSelectedDistance = true,
    double proposedMeters = 3,
    double gapSeconds = 0,
    DateTime? lastAccepted,
  }) => RecordGpsCreditRequest(
    position: position,
    proposedMeters: proposedMeters,
    breakRoute: breakRoute,
    gpsGapDurationSec: gapSeconds,
    speedDistanceMeters: null,
    recoveringFromSteps: recovering,
    precedingStationaryFix: null,
    lastAcceptedCapture: lastAccepted ?? at(1000),
    rawGapDurationSec: 0,
    activityType: 'running',
    algorithm: GpsFilterAlgorithm.ekf4State,
    usesSelectedDistance: usesSelectedDistance,
    startedAt: start,
    receivedAt: at(2500),
  );

  test(
    'GPS evaluator preserves the locked admission decision and raw sequence',
    () {
      final position = fix(1000);
      const live = LatLng(10, 106);
      final evidence = RecordGpsEvidence();
      final input = RecordGpsEvaluationInput(
        position: position,
        livePoint: live,
        rawDeviceSource: 'geolocator_position_stream',
        activityType: 'running',
        routePoints: const [],
        currentPoint: null,
        distanceAnchor: null,
        lastAcceptedCapture: null,
        pendingGapDurationSec: 0,
        resetAnchor: false,
        signalWeak: false,
        algorithm: GpsFilterAlgorithm.ekf4State,
        debugLocationMode: false,
        enablePreprocessing: false,
        shadowPreprocessing: false,
      );
      final actual = const DefaultRecordGpsEvaluator().evaluate(
        input: input,
        evidence: evidence,
      );
      final baseline = const WorkoutTrackingEngine().evaluateGpsUpdate(
        position: position,
        activityType: 'running',
        routePoints: const [],
        currentLatLng: null,
        distanceAnchorPoint: null,
        lastAcceptedPositionTime: null,
        rawGpsGapDurationSec: 0,
        shouldResetAnchorOnResume: false,
        wasGpsSignalWeak: false,
        debugLocationMode: false,
        usesSpeedDistance: false,
      );
      expect(actual.type, baseline.type);
      expect(actual.reason, baseline.reason);
      expect(actual.outcome, baseline.outcome);
      expect(actual.segmentMeters, baseline.segmentMeters);
      expect(actual.previewPoint, baseline.previewPoint);
      expect(evidence.nextSequence(), 1);
      expect(evidence.count, 0); // Evaluating never persists raw evidence.
    },
  );

  test('GPS ledger credit accepts one interval, rejects duplicate and gap', () {
    const port = DefaultRecordGpsCredit();
    final ledger = AdaptiveDistanceLedger(activityType: 'running');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
    final request = creditRequest(position: fix(2000));
    final first = port.credit(request: request, ledger: ledger);
    expect(first.distanceMeters, 3);
    expect(first.breakRoute, false);
    expect(first.admittedEnergy, (
      start: at(1000),
      end: at(2000),
      receivedAt: at(2500),
      meters: 3.0,
      ledgerGeneration: ledger.generation,
      supported: true,
      continuousCapture: true,
    ));
    expect(ledger.distanceMeters, 3);
    final repeated = port.credit(request: request, ledger: ledger);
    expect(repeated.distanceMeters, 0);
    expect(repeated.admittedEnergy, isNull);
    expect(repeated.breakRoute, true);
    expect(ledger.distanceMeters, 3);
    final gap = port.credit(
      request: creditRequest(position: fix(2000), gapSeconds: 6),
      ledger: ledger,
    );
    expect(gap.distanceMeters, 0);
    expect(gap.admittedEnergy, isNull);
    expect(gap.breakRoute, true);
    expect(ledger.distanceMeters, 3);
  });

  test('successful zero-metre credit still has an admission descriptor', () {
    final ledger = AdaptiveDistanceLedger(activityType: 'running');
    ledger.updateSources(atUs: 0, gpsAvailable: true, motionAvailable: false);
    final result = const DefaultRecordGpsCredit().credit(
      request: creditRequest(position: fix(2000), proposedMeters: 0),
      ledger: ledger,
    );
    expect(result.distanceMeters, 0);
    expect(result.admittedEnergy, isNotNull);
    expect(result.admittedEnergy!.meters, 0);
    expect(result.admittedEnergy!.ledgerGeneration, ledger.generation);
    expect(result.breakRoute, false);
  });

  test('missing ledger does not fabricate a canonical credit', () {
    const port = DefaultRecordGpsCredit();
    final request = creditRequest(position: fix(2000), proposedMeters: 4);
    final outcome = port.credit(request: request, ledger: null);
    // Legacy local-only fallback remains a proposal; integration path owns
    // whether an actual ledger is present.
    expect(outcome.distanceMeters, 4);
    expect(outcome.admittedEnergy, isNull);
    expect(outcome.breakRoute, false);
  });
}
