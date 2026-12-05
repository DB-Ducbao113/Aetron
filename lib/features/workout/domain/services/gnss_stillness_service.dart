import 'package:latlong2/latlong.dart';

enum GnssStillnessEvidence {
  unavailable,
  stationary,
  nonStationary;

  bool get isStationary => this == stationary;
}

/// Measurement ownership for the existing interim accepted-fix policy (12.01).
/// Its radius/speed parameters remain unsourced; this boundary does not grant
/// scientific acceptance. Absence of GNSS support cannot establish stillness.
class GnssStillnessService {
  const GnssStillnessService();

  static const _distance = Distance(roundResult: false);

  GnssStillnessEvidence evaluate({
    required String activityType,
    required LatLng acceptedPoint,
    required LatLng? previousAcceptedPoint,
    required double? speedMs,
    required double timeDeltaSec,
    required double gpsGapDurationSec,
  }) {
    if (previousAcceptedPoint == null || !(gpsGapDurationSec <= 0)) {
      return GnssStillnessEvidence.unavailable;
    }
    final delta = _distance.distance(previousAcceptedPoint, acceptedPoint);
    final hasSpeed = speedMs != null && speedMs.isFinite && speedMs >= 0;
    if (!delta.isFinite ||
        (!hasSpeed && (!timeDeltaSec.isFinite || timeDeltaSec <= 0))) {
      return GnssStillnessEvidence.unavailable;
    }
    final slow = hasSpeed ? speedMs <= 0.8 : delta / timeDeltaSec <= 0.8;
    return delta <= interimRadiusMeters(activityType) && slow
        ? GnssStillnessEvidence.stationary
        : GnssStillnessEvidence.nonStationary;
  }

  static double interimRadiusMeters(String activityType) =>
      switch (activityType.toLowerCase()) {
        'walking' => 2.2,
        'cycling' => 3.5,
        _ => 2.6,
      };
}
