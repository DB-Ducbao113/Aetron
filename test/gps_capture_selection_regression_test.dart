import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';

DateTime at(int us) => DateTime.utc(2026).add(Duration(microseconds: us));
void main() {
  for (final activity in ['walking', 'running', 'cycling']) {
    test('$activity whole capture evidence lost behind smaller phase subset', () {
      final results = <Map<String, Object?>>[];
      for (final jitter in [false, true]) {
        final a = WorkoutMotionAccounting();
        final ledger = AdaptiveDistanceLedger(activityType: activity);
        ledger.updateSources(
          atUs: 0,
          gpsAvailable: true,
          motionAvailable: false,
        );
        a.changeLane('gps', at(0), elapsedActiveUs: 0);
        final speed = activity == 'walking'
            ? 1.4
            : activity == 'running'
            ? 3.0
            : 3.5;
        a.observeGpsTimerEvent(
          at(0),
          elapsedActiveUs: 0,
          generation: 1,
          ordinal: 0,
          positive: false,
          running: true,
        );
        a.recordGpsAnchor(
          at(500000),
          at(590000),
          elapsedActiveUs: 590000,
          canSupportMotion: true,
          energyClockRunning: true,
        );
        final events = <({int us, String type, int ordinal})>[];
        for (var n = 1; n <= 60; n++) {
          events.add((
            us: n * 1000000 + (jitter && n.isEven ? 1000 : 0),
            type: 'tick',
            ordinal: n,
          ));
          if (n <= 59) {
            events.add((us: n * 1000000 + 590000, type: 'edge', ordinal: n));
          }
        }
        events.sort((x, y) => x.us.compareTo(y.us));
        for (final e in events) {
          if (e.type == 'tick') {
            a.observeGpsTimerEvent(
              at(e.us),
              elapsedActiveUs: e.us,
              generation: 1,
              ordinal: e.ordinal,
              positive: true,
              running: true,
            );
            a.addGpsMovementTick(at(e.us), elapsedActiveUs: e.us);
          } else {
            final end = e.ordinal * 1000000 + 500000, start = end - 1000000;
            expect(
              ledger.credit(
                DistanceSource.gps,
                startUs: start,
                endUs: end,
                meters: speed,
                receivedAtUs: e.us,
                supported: true,
                continuousCapture: true,
              ),
              isTrue,
            );
            a.recordGpsAnchor(
              at(end),
              at(e.us),
              elapsedActiveUs: e.us,
              distanceMeters: speed,
              canSupportMotion: true,
              energyClockRunning: true,
            );
            a.recordAdmittedGpsEnergyEdge(
              start: at(start),
              end: at(end),
              receivedAt: at(e.us),
              elapsedActiveUs: e.us,
              meters: speed,
              ledgerGeneration: ledger.generation,
              supported: true,
              continuousCapture: true,
              active: true,
            );
          }
        }
        final snap = a.buildSnapshot(
          elapsedActiveUs: 60100000,
          manualPausedUs: 0,
        );
        final profile = UserProfile(
          id: 'p',
          userId: 'q',
          weightKg: 74,
          heightCm: 170,
          gender: 'male',
          createdAt: at(0),
          updatedAt: at(0),
        );
        final energy = resolveRecordEnergy(
          profile: profile,
          activityType: activity,
          distanceMeters: ledger.distanceMeters,
          durationSec: 60,
          movingDurationSec: 59,
          coverage: snap,
          hasDistanceLedger: true,
          weightProvenance: WeightProvenance.userProfile,
          stepDistanceMeters: 0,
          gpsDistanceMeters: ledger.distanceMeters,
        );
        final c = snap.captureGpsEnergySupport!;
        results.add({
          'activity': activity,
          'jitter': jitter,
          'acceptedM': ledger.distanceMeters,
          'supportedMs': snap.partition().supportedMovingMs,
          'partialM': snap.partialGpsEnergySupport?.distanceMeters,
          'partialMs': snap.partialGpsEnergySupport?.movingMs,
          'captureM': c.distanceMeters,
          'captureMs': c.movingMs,
          'captureEdgeCount': c.selectedEdgeCount,
          'selectedM': energy.selectedGps?.distanceMeters,
          'selectedMs': energy.selectedGps?.movingMs,
          'kcal': energy.calculation.kcal,
          'unrounded': energy.calculation.unroundedKcal,
          'captureBasisChosen': energy.capture != null,
        });
      }
      if (Platform.environment['QA_RESULTS'] != null) {
        File(
          '${Platform.environment['QA_RESULTS']}/timer-phase-$activity.json',
        ).writeAsStringSync(
          const JsonEncoder.withIndent('  ').convert(results),
        );
      }
      final jitter = results.last;
      expect(
        jitter['selectedMs'],
        jitter['captureMs'],
        reason:
            'RED: complete admitted, bracketed, positive, consecutive whole capture edges exist inside the unchanged tick budget; smaller partial subset wins solely by null-coalescing priority',
      );
    });
  }
}
