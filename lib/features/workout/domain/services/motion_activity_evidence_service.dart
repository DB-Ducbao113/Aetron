import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gnss_stillness_service.dart';

/// Apple change-driven platform observations, without an Aetron model or cutoff.
class MotionActivityObservation {
  final bool stationary, walking, running, cycling, automotive, unknown;
  final int confidence;
  final DateTime startedAt, receivedAt;

  const MotionActivityObservation({
    required this.stationary,
    required this.walking,
    required this.running,
    required this.cycling,
    required this.automotive,
    required this.unknown,
    required this.confidence,
    required this.startedAt,
    required this.receivedAt,
  });

  static MotionActivityObservation? parse(Map<Object?, Object?> event) {
    const flags = [
      'stationary',
      'walking',
      'running',
      'cycling',
      'automotive',
      'unknown',
    ];
    if (event['available'] != true || flags.any((key) => event[key] is! bool)) {
      return null;
    }
    final confidence = event['confidence'],
        start = event['start_time_us'],
        receipt = event['received_time_us'];
    if (confidence is! int ||
        confidence < 0 ||
        confidence > 2 ||
        start is! int ||
        receipt is! int ||
        start > receipt ||
        start < 0 ||
        receipt > 9007199254740991) {
      return null;
    }
    return MotionActivityObservation(
      stationary: event['stationary'] as bool,
      walking: event['walking'] as bool,
      running: event['running'] as bool,
      cycling: event['cycling'] as bool,
      automotive: event['automotive'] as bool,
      unknown: event['unknown'] as bool,
      confidence: confidence,
      startedAt: DateTime.fromMicrosecondsSinceEpoch(start, isUtc: true),
      receivedAt: DateTime.fromMicrosecondsSinceEpoch(receipt, isUtc: true),
    );
  }

  GnssStillnessEvidence get evidence {
    final locomotion = walking || running || cycling;
    // Apple flags overlap; automotive+stationary is a documented stopped car.
    // Conflicting locomotion, unknown and all-false cannot establish stillness.
    if (unknown || (stationary && locomotion)) {
      return GnssStillnessEvidence.unavailable;
    }
    if (stationary) return GnssStillnessEvidence.stationary;
    if (locomotion || automotive) return GnssStillnessEvidence.nonStationary;
    return GnssStillnessEvidence.unavailable;
  }
}

/// Foreground iOS cue for admitted GNSS edges; unavailable elsewhere.
/// Source updates are change-driven, so no invented rate, expiry or confidence
/// threshold is applied. Native lifecycle invalidation clears the last cue.
class MotionActivityEvidenceService {
  static const channel = EventChannel('com.aetron.app/motion_activity');
  final void Function(Map<Object?, Object?>)? onObservation;
  final DateTime Function() _now;
  DateTime? _deliveredAt;
  StreamSubscription<dynamic>? _subscription;
  MotionActivityObservation? _current;
  int _generation = 0;

  MotionActivityEvidenceService({this.onObservation, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  Future<void> start() async {
    final generation = ++_generation;
    _current = null;
    final old = _subscription;
    _subscription = null;
    await old?.cancel();
    if (generation != _generation ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    _subscription = channel.receiveBroadcastStream().listen(
      (event) {
        if (generation != _generation) return;
        if (event is Map) {
          acceptEvent(Map<Object?, Object?>.from(event));
        } else {
          _current = null;
        }
      },
      onError: (Object error) {
        if (generation == _generation) {
          acceptEvent({'available': false, 'reason': 'stream_error'});
        }
      },
      onDone: () {
        if (generation == _generation) {
          acceptEvent({'available': false, 'reason': 'stream_done'});
        }
      },
    );
  }

  /// The unchanged payload can be archived independently of classifier use.
  @visibleForTesting
  void acceptEvent(Map<Object?, Object?> event) {
    final delivered = _now().toUtc();
    final next = MotionActivityObservation.parse(event);
    // Preserve original valid contract values, never arbitrary codec payloads
    // that could poison checkpoint JSON (NaN, non-string maps, extra fields).
    const fields = [
      'available',
      'stationary',
      'walking',
      'running',
      'cycling',
      'automotive',
      'unknown',
      'confidence',
      'start_time_us',
      'received_time_us',
    ];
    const reasons = {
      'inactive',
      'unsupported',
      'permission_unavailable',
      'awaiting_current',
      'no_observation',
      'cancelled',
      'stream_error',
      'stream_done',
    };
    onObservation?.call(
      Map<Object?, Object?>.unmodifiable({
        if (next != null)
          for (final key in fields) key: event[key]
        else ...{
          'available': false,
          'reason':
              event['available'] == false && reasons.contains(event['reason'])
              ? event['reason']
              : 'malformed_native_event',
          if (event['received_time_us'] is int &&
              (event['received_time_us'] as int) >= 0 &&
              (event['received_time_us'] as int) <= 9007199254740991)
            'received_time_us': event['received_time_us'],
        },
        'app_received_time_us': delivered.microsecondsSinceEpoch,
      }),
    );
    if (next == null) {
      _current = null;
      return;
    }
    final previous = _current;
    if (previous != null &&
        (next.startedAt.isBefore(previous.startedAt) ||
            next.receivedAt.isBefore(previous.receivedAt))) {
      return;
    }
    _current = next;
    _deliveredAt = delivered;
  }

  GnssStillnessEvidence evidenceAt(DateTime captureTime) {
    final current = _current;
    return current == null ||
            captureTime.isBefore(current.receivedAt) ||
            (_deliveredAt != null && captureTime.isBefore(_deliveredAt!))
        ? GnssStillnessEvidence.unavailable
        : current.evidence;
  }

  GnssStillnessEvidence evidenceForEdge({
    required DateTime? start,
    required DateTime end,
    required bool hasGap,
  }) {
    final current = _current;
    if (start == null ||
        hasGap ||
        !end.isAfter(start) ||
        current == null ||
        start.isBefore(current.receivedAt) ||
        (_deliveredAt != null && start.isBefore(_deliveredAt!))) {
      return GnssStillnessEvidence.unavailable;
    }
    return evidenceAt(end);
  }

  Future<void> stop() async {
    ++_generation;
    _current = null;
    final old = _subscription;
    _subscription = null;
    await old?.cancel();
  }
}
