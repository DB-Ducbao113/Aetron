import 'package:fitness_exercise_application/features/workout/domain/services/record_oak_activity_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_step_epoch.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_motion_timeline.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_evidence.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_distance_proposal.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_filter_algorithm.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_timer_registry.dart';
import 'package:fitness_exercise_application/core/services/sensor/step_sensor_types.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GPS geometry proposal never admits metres on its own', () {
    const proposal = RecordGpsDistanceProposal();
    const oldPoint = LatLng(10, 106);
    const newPoint = LatLng(10.00001, 106);
    final suppressed = proposal.metres(
      shouldAddDistance: false,
      usesSelectedDistance: true,
      algorithm: GpsFilterAlgorithm.ekf4State,
      previousFilteredPoint: oldPoint,
      displayRoutePoint: newPoint,
      legacySegmentMeters: 500,
      speedDistanceMeters: 30,
    );
    expect(suppressed, 0);
    final selected = proposal.metres(
      shouldAddDistance: true,
      usesSelectedDistance: true,
      algorithm: GpsFilterAlgorithm.ekf4State,
      previousFilteredPoint: oldPoint,
      displayRoutePoint: newPoint,
      legacySegmentMeters: 500,
      speedDistanceMeters: 30,
    );
    expect(selected, greaterThan(1));
    expect(selected, lessThan(2));
    expect(
      proposal.metres(
        shouldAddDistance: true,
        usesSelectedDistance: false,
        algorithm: GpsFilterAlgorithm.acceptedGnss,
        previousFilteredPoint: oldPoint,
        displayRoutePoint: newPoint,
        legacySegmentMeters: 4,
        speedDistanceMeters: null,
      ),
      4,
    );
    expect(
      proposal.metres(
        shouldAddDistance: true,
        usesSelectedDistance: true,
        algorithm: GpsFilterAlgorithm.adaptiveIirSpeed,
        previousFilteredPoint: oldPoint,
        displayRoutePoint: newPoint,
        legacySegmentMeters: 4,
        speedDistanceMeters: 2.5,
      ),
      2.5,
    );
  });

  testWidgets(
    'timer ownership cancels active clocks but retains pause countdown',
    (tester) async {
      final timers = RecordTimerRegistry();
      addTearDown(timers.cancelAll);
      var ticks = 0;
      var countdown = 0;
      timers.start(
        RecordTimerKind.uiTicker,
        const Duration(seconds: 1),
        (_) => ticks++,
      );
      timers.start(
        RecordTimerKind.pauseAutoStop,
        const Duration(seconds: 1),
        (_) => countdown++,
      );
      await tester.pump(const Duration(seconds: 1));
      expect(ticks, greaterThan(0));
      expect(countdown, greaterThan(0));
      timers.cancelRecordingTimers();
      expect(timers.isActive(RecordTimerKind.uiTicker), false);
      expect(timers.isActive(RecordTimerKind.pauseAutoStop), true);
      final oldTicks = ticks;
      final oldCountdown = countdown;
      await tester.pump(const Duration(seconds: 1));
      expect(ticks, oldTicks);
      expect(countdown, greaterThan(oldCountdown));
      timers.cancelAll();
      expect(timers.isActive(RecordTimerKind.pauseAutoStop), false);
    },
  );

  test(
    'raw GPS evidence retains sample chronology and immutable snapshots',
    () {
      final evidence = RecordGpsEvidence();
      final time = DateTime.utc(2026, 12, 11);
      Position position(double lat) => Position(
        latitude: lat,
        longitude: 106,
        timestamp: time,
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
      expect(evidence.nextSequence(), 0);
      evidence.append(position(10));
      final frozen = evidence.snapshot();
      evidence.append(position(11));
      expect(frozen.length, 1);
      expect(evidence.snapshot().length, 2);
      expect(() => frozen.add(position(12)), throwsUnsupportedError);
      expect(evidence.nextSequence(), 1);
      evidence.reset();
      expect(evidence.count, 0);
      expect(evidence.nextSequence(), 0);
      expect(frozen.length, 1);
    },
  );

  group('Motion evidence timeline ownership', () {
    test('source transitions request clearing old-source cadence evidence', () {
      final timeline = RecordMotionTimeline();
      expect(timeline.observeSource(StepSensorSource.unknown), false);
      expect(timeline.observeSource(StepSensorSource.iosCoreMotion), false);
      expect(timeline.observeSource(StepSensorSource.iosCoreMotion), false);
      expect(timeline.observeSource(StepSensorSource.androidStepCounter), true);
      expect(timeline.source, StepSensorSource.androidStepCounter);
      timeline.reset();
      expect(timeline.source, StepSensorSource.unknown);
    });

    test('recovery resets timestamps and native-distance availability', () {
      final timeline = RecordMotionTimeline();
      final now = DateTime.utc(2026, 12, 11);
      timeline.markResumed(now);
      timeline.recordSupportedStep(now);
      timeline.recordMotionCapture(now);
      timeline.setNativeDistanceAvailable(true);
      expect(timeline.resumedAt, now);
      expect(timeline.lastSupportedStepAt, now);
      expect(timeline.lastMotionCapture, now);
      expect(timeline.nativeDistanceAvailable, true);
      timeline.clearMotionCapture();
      expect(timeline.lastMotionCapture, isNull);
      timeline.reset();
      expect(timeline.resumedAt, isNull);
      expect(timeline.lastSupportedStepAt, isNull);
      expect(timeline.nativeDistanceAvailable, false);
    });
  });

  group('GPS timeline ownership', () {
    test('a restarted stream is not success until a fresh fix is seen', () {
      final timeline = RecordGpsTimeline();
      final now = DateTime.utc(2026, 12, 11);
      timeline.receivedAt(now);
      timeline.requestAnchorReset();
      timeline.beginRecovery(now);
      expect(timeline.recovering, true);
      expect(timeline.lastRecoveryAttempt, now);
      timeline.awaitFreshEvidence('stream_error');
      timeline.endRecoveryAttempt();
      expect(
        timeline.acknowledgeRecoveryEvidence(isFutureCapture: true),
        isNull,
      );
      expect(
        timeline.acknowledgeRecoveryEvidence(isFutureCapture: false),
        'stream_error',
      );
      expect(
        timeline.acknowledgeRecoveryEvidence(isFutureCapture: false),
        isNull,
      );
      timeline.acknowledgeAnchorReset();
      expect(timeline.needsAnchorReset, false);
      timeline.reset();
      expect(timeline.lastReceivedAt, isNull);
      expect(timeline.lastRecoveryAttempt, isNull);
    });

    test('route anchor and chronological samples are session scoped', () {
      final timeline = RecordGpsTimeline();
      final first = DateTime.utc(2026, 12, 11);
      const anchor = LatLng(10, 106);
      timeline.accepted(first);
      timeline.stationary(first);
      timeline.setDistanceAnchor(anchor);
      expect(timeline.distanceAnchor, anchor);
      expect(timeline.lastAcceptedCapture, first);
      expect(timeline.stationaryCapture, first);
      timeline.startStream(first);
      expect(timeline.lastReceivedAt, first);
      timeline.reset();
      expect(timeline.distanceAnchor, isNull);
      expect(timeline.lastAcceptedCapture, isNull);
      expect(timeline.stationaryCapture, isNull);
    });
  });

  group('Native and legacy step epoch', () {
    test('paused legacy cumulative counts do not become active steps', () {
      final epoch = RecordStepEpoch();
      expect(epoch.legacyActiveUpdate(100), (
        activeSteps: 100,
        deltaSteps: 100,
      ));
      expect(
        epoch.acceptNative(totalSessionSteps: 100, activeSessionSteps: 100),
        100,
      );
      epoch.observeLegacyPaused(115);
      epoch.observeLegacyPaused(125);
      expect(epoch.legacyActiveUpdate(135), (activeSteps: 110, deltaSteps: 10));
      expect(
        epoch.acceptNative(totalSessionSteps: 135, activeSessionSteps: 110),
        10,
      );
      epoch.reset();
      expect(epoch.lastObservedActiveSteps, 0);
      expect(epoch.legacyActiveUpdate(8), (activeSteps: 8, deltaSteps: 8));
    });

    test(
      'delayed observations advance baseline without creating new credit',
      () {
        final epoch = RecordStepEpoch();
        epoch.observeNativeWhilePaused(20);
        epoch.consumeHistoricalNative(23);
        epoch.consumeHistoricalNative(21);
        expect(epoch.lastObservedActiveSteps, 23);
        expect(
          epoch.acceptNative(totalSessionSteps: 28, activeSessionSteps: 28),
          5,
        );
      },
    );
  });

  group('GPS speed window ownership', () {
    test('newest sample has greater weight; capacity drops oldest sample', () {
      final window = RecordSpeedWindow(capacity: 3);
      expect(window.speedKmh, 0);
      window.add(10);
      window.add(20);
      window.add(30);
      expect(window.speedKmh, closeTo((10 + 40 + 90) / 6, 1e-12));
      window.add(40);
      expect(window.sampleCount, 3);
      expect(window.speedKmh, closeTo((20 + 60 + 120) / 6, 1e-12));
      window.clear();
      expect(window.speedKmh, 0);
    });

    test('speed domain clamp does not affect distance accounting', () {
      final window = RecordSpeedWindow();
      window.add(-100);
      window.add(100);
      expect(window.speedKmh, 40);
      expect(window.sampleCount, 2);
    });
  });

  group('Oak activity timeline ownership', () {
    final origin = DateTime.utc(2026, 12, 11);
    DateTime at(int seconds) => origin.add(Duration(seconds: seconds));

    test('continuous quiet windows support the existing 3s pause rule', () {
      final timeline = RecordOakActivityTimeline();
      for (var second = 1; second <= 4; second++) {
        timeline.observe(
          activity: (end: at(second), isQuiet: true),
          capturedAt: at(second),
          now: at(second),
          activeSince: origin,
          enabled: true,
        );
      }
      expect(
        timeline.isAutoPaused(
          now: at(4),
          previousAutoPaused: false,
          threshold: const Duration(seconds: 3),
        ),
        true,
      );
      timeline.observe(
        activity: (end: at(5), isQuiet: false),
        capturedAt: at(5),
        now: at(5),
        activeSince: origin,
        enabled: true,
      );
      expect(
        timeline.isAutoPaused(
          now: at(5),
          previousAutoPaused: false,
          threshold: const Duration(seconds: 3),
        ),
        false,
      );
    });

    test(
      'missing, future, pre-resume and stale windows never establish pause',
      () {
        final timeline = RecordOakActivityTimeline();
        timeline.observe(
          activity: (end: at(3), isQuiet: true),
          capturedAt: at(2),
          now: at(2),
          activeSince: origin,
          enabled: true,
        );
        timeline.observe(
          activity: (end: at(3), isQuiet: true),
          capturedAt: at(3),
          now: at(3),
          activeSince: at(3),
          enabled: true,
        );
        timeline.observe(
          activity: (end: at(3), isQuiet: true),
          capturedAt: at(3),
          now: at(3),
          activeSince: origin,
          enabled: false,
        );
        expect(
          timeline.isAutoPaused(
            now: at(3),
            previousAutoPaused: false,
            threshold: const Duration(seconds: 3),
          ),
          false,
        );
        timeline.observe(
          activity: (end: at(4), isQuiet: true),
          capturedAt: at(4),
          now: at(4),
          activeSince: origin,
          enabled: true,
        );
        expect(
          timeline.isAutoPaused(
            now: at(7),
            previousAutoPaused: false,
            threshold: const Duration(seconds: 3),
          ),
          false,
        );
        timeline.clear();
        expect(
          timeline.isAutoPaused(
            now: at(4),
            previousAutoPaused: true,
            threshold: const Duration(seconds: 3),
          ),
          false,
        );
      },
    );
  });
}
