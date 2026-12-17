import 'package:latlong2/latlong.dart';

/// Owns GPS temporal anchors and recovery state for a single recording.
/// Route admission and distance remain separate responsibilities.
final class RecordGpsTimeline {
  DateTime? _lastAcceptedCapture;
  DateTime? _stationaryCapture;
  DateTime? _lastReceivedAt;
  DateTime? _lastRecoveryAttempt;
  LatLng? _distanceAnchor;
  bool _needsAnchorReset = false;
  bool _rejectedEdge = false;
  bool _recovering = false;
  bool _awaitingFreshEvidence = false;
  String? _recoveryReason;

  DateTime? get lastAcceptedCapture => _lastAcceptedCapture;
  DateTime? get stationaryCapture => _stationaryCapture;
  DateTime? get lastReceivedAt => _lastReceivedAt;
  DateTime? get lastRecoveryAttempt => _lastRecoveryAttempt;
  LatLng? get distanceAnchor => _distanceAnchor;
  bool get needsAnchorReset => _needsAnchorReset;
  bool get hasRejectedEdge => _rejectedEdge;
  bool get recovering => _recovering;

  void accepted(DateTime? capture) {
    _lastAcceptedCapture = capture;
    _rejectedEdge = false;
  }

  void rejectEdge() => _rejectedEdge = true;
  void stationary(DateTime? capture) => _stationaryCapture = capture;
  void setDistanceAnchor(LatLng? point) => _distanceAnchor = point;
  void receivedAt(DateTime receipt) => _lastReceivedAt = receipt;
  void requestAnchorReset() => _needsAnchorReset = true;
  void acknowledgeAnchorReset() => _needsAnchorReset = false;

  void startStream(DateTime now) {
    _lastRecoveryAttempt = null;
    _awaitingFreshEvidence = false;
    _recoveryReason = null;
    _lastReceivedAt = now;
  }

  void beginRecovery(DateTime now) {
    _recovering = true;
    _lastRecoveryAttempt = now;
  }

  void endRecoveryAttempt() => _recovering = false;

  void awaitFreshEvidence(String reason) {
    _awaitingFreshEvidence = true;
    _recoveryReason = reason;
  }

  /// Fresh position acknowledgement is intentionally distinct from a stream
  /// restart or an unverified future-dated capture.
  String? acknowledgeRecoveryEvidence({required bool isFutureCapture}) {
    if (!_awaitingFreshEvidence || isFutureCapture) return null;
    _awaitingFreshEvidence = false;
    final reason = _recoveryReason ?? 'stream_restored';
    _recoveryReason = null;
    return reason;
  }

  void reset() {
    _lastAcceptedCapture = null;
    _stationaryCapture = null;
    _lastReceivedAt = null;
    _lastRecoveryAttempt = null;
    _distanceAnchor = null;
    _needsAnchorReset = false;
    _rejectedEdge = false;
    _recovering = false;
    _awaitingFreshEvidence = false;
    _recoveryReason = null;
  }
}
