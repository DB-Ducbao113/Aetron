import 'package:geolocator/geolocator.dart';

/// Admission-only boundary. It never grants distance ownership or mutates a
/// GPS filter; canonical source arbitration and the ledger remain authoritative.
abstract interface class RecordGpsObservationPolicy {
  bool hasUsableCoordinates(Position position);

  bool isFutureCapture(Position position, DateTime receivedAt);

  String archiveSource({
    required bool isSignalWeak,
    required bool requiresAnchorReset,
    required bool isFutureCapture,
  });
}

final class DefaultRecordGpsObservationPolicy
    implements RecordGpsObservationPolicy {
  const DefaultRecordGpsObservationPolicy();

  @override
  bool hasUsableCoordinates(Position position) =>
      position.latitude.isFinite &&
      position.longitude.isFinite &&
      position.latitude.abs() <= 90.0 &&
      position.longitude.abs() <= 180.0;

  @override
  bool isFutureCapture(Position position, DateTime receivedAt) =>
      position.timestamp.isAfter(receivedAt);

  @override
  String archiveSource({
    required bool isSignalWeak,
    required bool requiresAnchorReset,
    required bool isFutureCapture,
  }) {
    // Keep legacy weak-signal labels; lifecycle reanchors are normal stream
    // observations and do not prove a rescue/restart acquisition origin.
    final source = isSignalWeak
        ? 'geolocator_position_stream_recovery'
        : 'geolocator_position_stream';
    return isFutureCapture ? '${source}_future_at_receipt' : source;
  }
}
