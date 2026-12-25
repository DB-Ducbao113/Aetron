import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_recovery_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_gps_recovery_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  final start = DateTime.utc(2026, 12, 11, 8);
  DateTime at(int sec) => start.add(Duration(seconds: sec));
  Position fix(int sec) => Position(
    latitude: 10,
    longitude: 106,
    timestamp: at(sec),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 1,
    speedAccuracy: 1,
  );

  test(
    'recovery admission rejects stale, out-of-order, and pre-start fixes',
    () {
      const policy = RecordGpsRecoveryPolicy();
      expect(policy.canRetry(at(20), at(6)), false);
      expect(policy.canRetry(at(21), at(6)), true);
      expect(
        policy.isEligibleRescue(
          fix: fix(20),
          now: at(20),
          startedAt: at(8),
          lastRawCapture: at(19),
        ),
        true,
      );
      expect(
        policy.isEligibleRescue(
          fix: fix(20),
          now: at(26),
          startedAt: at(8),
          lastRawCapture: at(19),
        ),
        false,
      );
      expect(
        policy.isEligibleRescue(
          fix: fix(20),
          now: at(20),
          startedAt: at(21),
          lastRawCapture: null,
        ),
        false,
      );
      expect(
        policy.isEligibleRescue(
          fix: fix(20),
          now: at(20),
          startedAt: at(8),
          lastRawCapture: at(20),
        ),
        false,
      );
    },
  );

  test('restart retains pending evidence until an actual fresh fix', () async {
    final timeline = RecordGpsTimeline();
    var now = at(20);
    var starts = 0;
    var cancels = 0;
    var subscriptions = 0;
    var rescueAccepted = 0;
    final controller = RecordGpsRecoveryController(
      timeline: timeline,
      now: () => now,
      canRun: () => true,
      isMounted: () => true,
      startedAt: () => at(0),
      lastRawCapture: () => at(18),
      readRescueFix: () async => fix(19),
      onRescueFix: (_) => rescueAccepted++,
      cancelStream: () async => cancels++,
      subscribe: (_) async => subscriptions++,
      onStart: (_) => starts++,
      onFailure: (_, _) => fail('unexpected recovery failure'),
    );
    await controller.recover('Running', reason: 'stale_stream');
    expect(starts, 1);
    expect(cancels, 1);
    expect(subscriptions, 1);
    expect(rescueAccepted, 1);
    expect(timeline.recovering, false);
    expect(timeline.acknowledgeRecoveryEvidence(isFutureCapture: true), isNull);
    expect(
      timeline.acknowledgeRecoveryEvidence(isFutureCapture: false),
      'stale_stream',
    );
    await controller.recover('Running', reason: 'stream_done');
    expect(starts, 1); // cooldown: no second attempt.
    now = at(35);
    await controller.recover('Running', reason: 'stream_done');
    expect(starts, 2);
  });

  test('async cancellation after session end never resubscribes', () async {
    final timeline = RecordGpsTimeline();
    final rescue = Completer<Position?>();
    var canRun = true;
    var cancels = 0;
    var subscribes = 0;
    final controller = RecordGpsRecoveryController(
      timeline: timeline,
      now: () => at(20),
      canRun: () => canRun,
      isMounted: () => canRun,
      startedAt: () => at(0),
      lastRawCapture: () => null,
      readRescueFix: () => rescue.future,
      onRescueFix: (_) => fail('rescue after stop'),
      cancelStream: () async => cancels++,
      subscribe: (_) async => subscribes++,
      onStart: (_) {},
      onFailure: (_, _) => fail('unexpected recovery failure'),
    );
    final pending = controller.recover('Walking', reason: 'stale_stream');
    expect(timeline.recovering, true);
    canRun = false;
    rescue.complete(fix(20));
    await pending;
    expect(cancels, 1);
    expect(subscribes, 0);
    expect(timeline.recovering, false);
  });

  test('failed restart unlocks future recovery after cooldown', () async {
    final timeline = RecordGpsTimeline();
    var failures = 0;
    final controller = RecordGpsRecoveryController(
      timeline: timeline,
      now: () => at(20),
      canRun: () => true,
      isMounted: () => true,
      startedAt: () => null,
      lastRawCapture: () => null,
      readRescueFix: () async => null,
      onRescueFix: (_) => fail('unexpected fix'),
      cancelStream: () async {},
      subscribe: (_) async => throw StateError('broken sensor'),
      onStart: (_) {},
      onFailure: (reason, error) {
        expect(reason, 'stream_error');
        failures++;
      },
    );
    await controller.recover('Running', reason: 'stream_error');
    expect(failures, 1);
    expect(timeline.recovering, false);
    expect(timeline.lastRecoveryAttempt, at(20));
  });
}
