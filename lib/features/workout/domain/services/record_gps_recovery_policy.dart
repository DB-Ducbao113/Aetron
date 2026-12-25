import 'package:geolocator/geolocator.dart';

/// Temporal acceptance only; a stream restart is not GPS recovery evidence.
final class RecordGpsRecoveryPolicy {
  const RecordGpsRecoveryPolicy({
    this.cooldown = const Duration(seconds: 15),
    this.rescueFreshness = const Duration(seconds: 5),
  });

  final Duration cooldown;
  final Duration rescueFreshness;

  bool canRetry(DateTime now, DateTime? lastAttempt) =>
      lastAttempt == null || now.difference(lastAttempt) >= cooldown;

  bool isEligibleRescue({
    required Position fix,
    required DateTime now,
    required DateTime? startedAt,
    required DateTime? lastRawCapture,
  }) {
    final capture = fix.timestamp;
    if (capture.isAfter(now) || now.difference(capture) > rescueFreshness) {
      return false;
    }
    if (startedAt != null && capture.isBefore(startedAt)) return false;
    if (lastRawCapture != null && !capture.isAfter(lastRawCapture)) {
      return false;
    }
    return true;
  }
}
