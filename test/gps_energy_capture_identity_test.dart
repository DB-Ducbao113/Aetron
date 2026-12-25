import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';

final _origin = DateTime.utc(2026);
DateTime _at(int us) => _origin.add(Duration(microseconds: us));

MotionCoverageSnapshot _scenario({
  int clockDriftPpm = 100,
  int startOffsetUs = 0,
  int endOffsetUs = 0,
  double offeredMeters = 1,
  bool supported = true,
  bool continuousCapture = true,
  bool active = true,
  bool captureClockRunning = true,
  bool duplicateOffer = false,
  bool changeLedgerGeneration = false,
  bool changeLane = false,
  bool reverseWallClock = false,
}) {
  final accounting = WorkoutMotionAccounting();
  DateTime receipt(int activeUs) =>
      _at(activeUs + activeUs * clockDriftPpm ~/ 1000000);
  accounting.changeLane('gps', _at(0), elapsedActiveUs: 0);
  accounting.observeGpsTimerEvent(
    _at(0),
    elapsedActiveUs: 0,
    generation: 1,
    ordinal: 0,
    positive: false,
    running: true,
  );
  accounting.recordGpsAnchor(
    _at(250000),
    receipt(340000),
    elapsedActiveUs: 340000,
    canSupportMotion: true,
    energyClockRunning: captureClockRunning,
  );
  final events = [
    for (var i = 1; i <= 8; i++) (us: i * 1020000, gps: false, index: i),
    for (var i = 1; i <= 7; i++)
      (us: i * 1000000 + 340000, gps: true, index: i),
  ]..sort((a, b) => a.us.compareTo(b.us));
  for (final event in events) {
    if (!event.gps) {
      accounting.addGpsMovementTick(
        receipt(event.us),
        elapsedActiveUs: event.us,
      );
      accounting.observeGpsTimerEvent(
        receipt(event.us),
        elapsedActiveUs: event.us,
        generation: 1,
        ordinal: event.index,
        positive: true,
        running: true,
      );
      continue;
    }
    final end = event.index * 1000000 + 250000;
    if (changeLane && event.index == 3) {
      accounting.changeLane(null, receipt(event.us), elapsedActiveUs: event.us);
      accounting.changeLane(
        'gps',
        receipt(event.us),
        elapsedActiveUs: event.us,
      );
    }
    if (reverseWallClock && event.index == 3) {
      accounting.observeWallClock(_at(0), elapsedActiveUs: event.us);
    }
    accounting.recordGpsAnchor(
      _at(end),
      receipt(event.us),
      elapsedActiveUs: event.us,
      distanceMeters: 1,
      canSupportMotion: true,
      energyClockRunning: captureClockRunning,
    );
    for (var repeat = 0; repeat < (duplicateOffer ? 2 : 1); repeat++) {
      accounting.recordAdmittedGpsEnergyEdge(
        start: _at(end - 1000000 + startOffsetUs),
        end: _at(end + endOffsetUs),
        receivedAt: receipt(event.us),
        elapsedActiveUs: event.us,
        meters: offeredMeters,
        ledgerGeneration: changeLedgerGeneration && event.index >= 3 ? 2 : 1,
        supported: supported,
        continuousCapture: continuousCapture,
        active: active,
      );
    }
  }
  return accounting.buildSnapshot(elapsedActiveUs: 8160000, manualPausedUs: 0);
}

void main() {
  test(
    'admitted capture identity survives independent receipt clock drift',
    () {
      for (final drift in [-100, 100]) {
        final snapshot = _scenario(clockDriftPpm: drift);
        expect(snapshot.partition().supportedMovingMs, greaterThan(6000));
        expect(snapshot.partialGpsEnergySupport, isNull);
        final evidence = snapshot.captureGpsEnergySupport;
        expect(evidence, isNotNull);
        expect(evidence!.distanceMeters, 6);
        expect(evidence.selectedEdgeCount, 6);
        expect(
          evidence.movingMs,
          lessThanOrEqualTo(snapshot.partition().supportedMovingMs),
        );
        expect(evidence.captureDurationUs, greaterThan(5998000));
        expect(evidence.captureDurationUs, lessThan(6002000));
      }
    },
  );

  test('exact capture and admitted metres are required without tolerance', () {
    for (final snapshot in [
      _scenario(clockDriftPpm: 0, startOffsetUs: 1),
      _scenario(clockDriftPpm: 0, endOffsetUs: 1),
      _scenario(clockDriftPpm: 0, offeredMeters: 1.000000001),
      _scenario(clockDriftPpm: 0, supported: false),
      _scenario(clockDriftPpm: 0, continuousCapture: false),
      _scenario(clockDriftPpm: 0, active: false),
      _scenario(clockDriftPpm: 0, captureClockRunning: false),
    ]) {
      expect(snapshot.captureGpsEnergySupport, isNull);
    }
  });

  test(
    'duplicate offers cannot extend energy; generation changes invalidate it',
    () {
      final once = _scenario(clockDriftPpm: 0).captureGpsEnergySupport;
      expect(once, isNotNull);
      expect(
        _scenario(
          clockDriftPpm: 0,
          duplicateOffer: true,
        ).captureGpsEnergySupport,
        once,
      );
      expect(
        _scenario(
          clockDriftPpm: 0,
          changeLedgerGeneration: true,
        ).captureGpsEnergySupport,
        isNull,
      );
    },
  );

  test('capture identity cannot bridge pause ownership or clock reversal', () {
    final resumed = _scenario(clockDriftPpm: 0, changeLane: true);
    expect(resumed.captureGpsEnergySupport?.distanceMeters, 4);
    expect(
      _scenario(
        clockDriftPpm: 0,
        reverseWallClock: true,
      ).captureGpsEnergySupport,
      isNull,
    );
  });
}
