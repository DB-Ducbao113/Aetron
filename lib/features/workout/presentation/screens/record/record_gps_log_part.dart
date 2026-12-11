part of 'record_providers.dart';

extension _RecordGpsLog on WorkoutSessionNotifier {
  void _logGpsHealthEvent({
    required String eventType,
    required String message,
    required String reason,
    String logLevel = 'info',
    Object? error,
    Duration? silence,
    Map<String, dynamic>? payloadOverrides,
  }) => _gpsDiagnostics.logGpsHealthEvent(
    state: _processingState,
    lastGpsEventTime: _gpsTimeline.lastReceivedAt,
    now: _clock.now,
    eventType: eventType,
    message: message,
    reason: reason,
    logLevel: logLevel,
    error: error,
    silence: silence,
    payloadOverrides: payloadOverrides,
  );
}
