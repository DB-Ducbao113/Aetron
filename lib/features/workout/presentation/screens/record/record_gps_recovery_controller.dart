import 'dart:async';

import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_recovery_policy.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_gps_timeline.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Owns the asynchronous retry sequence, not the sensor or workout state.
/// Dependencies are callbacks so a recovery can be tested without hardware.
final class RecordGpsRecoveryController {
  RecordGpsRecoveryController({
    required RecordGpsTimeline timeline,
    required DateTime Function() now,
    required bool Function() canRun,
    required bool Function() isMounted,
    required DateTime? Function() startedAt,
    required DateTime? Function() lastRawCapture,
    required Future<Position?> Function() readRescueFix,
    required void Function(Position) onRescueFix,
    required Future<void> Function() cancelStream,
    required Future<void> Function(String activityType) subscribe,
    required void Function(String reason) onStart,
    required void Function(String reason, Object error) onFailure,
    RecordGpsRecoveryPolicy policy = const RecordGpsRecoveryPolicy(),
  }) : _timeline = timeline,
       _now = now,
       _canRun = canRun,
       _isMounted = isMounted,
       _startedAt = startedAt,
       _lastRawCapture = lastRawCapture,
       _readRescueFix = readRescueFix,
       _onRescueFix = onRescueFix,
       _cancelStream = cancelStream,
       _subscribe = subscribe,
       _onStart = onStart,
       _onFailure = onFailure,
       _policy = policy;

  final RecordGpsTimeline _timeline;
  final DateTime Function() _now;
  final bool Function() _canRun;
  final bool Function() _isMounted;
  final DateTime? Function() _startedAt;
  final DateTime? Function() _lastRawCapture;
  final Future<Position?> Function() _readRescueFix;
  final void Function(Position) _onRescueFix;
  final Future<void> Function() _cancelStream;
  final Future<void> Function(String activityType) _subscribe;
  final void Function(String reason) _onStart;
  final void Function(String reason, Object error) _onFailure;
  final RecordGpsRecoveryPolicy _policy;

  Future<void> recover(String activityType, {required String reason}) async {
    if (_timeline.recovering || !_canRun()) return;
    final now = _now();
    if (!_policy.canRetry(now, _timeline.lastRecoveryAttempt)) {
      debugPrint('[Workout] GPS recovery skipped (cooldown active)');
      return;
    }
    _timeline.beginRecovery(now);
    try {
      debugPrint('[Workout] attempting GPS recovery reason=$reason');
      _onStart(reason);
      // Never use cached last-known fixes as a rescue point.
      Position? rescue;
      try {
        rescue = await _readRescueFix();
      } on TimeoutException {
        // An optional one-shot read must not prevent stream replacement.
      }
      if (rescue != null && _isMounted() && _canRun()) {
        if (_policy.isEligibleRescue(
          fix: rescue,
          now: _now(),
          startedAt: _startedAt(),
          lastRawCapture: _lastRawCapture(),
        )) {
          _onRescueFix(rescue);
        } else {
          debugPrint(
            '[Workout] ignored stale rescue position: timestamp=${rescue.timestamp}, '
            'age=${_now().difference(rescue.timestamp).abs().inSeconds}s',
          );
        }
      }
      await _cancelStream();
      if (!_canRun()) return;
      await _subscribe(activityType);
      // Restart is provisional. Only a later fresh fix confirms success.
      _timeline.awaitFreshEvidence(reason);
      debugPrint(
        '[Workout] GPS stream restarted, awaiting fresh fix evidence...',
      );
    } catch (e) {
      debugPrint('[Workout] GPS recovery failed: $e');
      _onFailure(reason, e);
    } finally {
      _timeline.endRecoveryAttempt();
    }
  }
}
