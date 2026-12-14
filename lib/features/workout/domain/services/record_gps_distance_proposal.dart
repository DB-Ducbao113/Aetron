import 'package:fitness_exercise_application/features/workout/domain/services/gps_filter_algorithm.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Proposes distance from the active causal filter. This is not admission:
/// the exclusive ledger still decides whether any metres are credited.
final class RecordGpsDistanceProposal {
  const RecordGpsDistanceProposal();

  double metres({
    required bool shouldAddDistance,
    required bool usesSelectedDistance,
    required GpsFilterAlgorithm algorithm,
    required LatLng? previousFilteredPoint,
    required LatLng displayRoutePoint,
    required double legacySegmentMeters,
    required double? speedDistanceMeters,
  }) {
    if (!shouldAddDistance) return 0;
    if (algorithm == GpsFilterAlgorithm.adaptiveIirSpeed) {
      return speedDistanceMeters ?? 0;
    }
    if (usesSelectedDistance && previousFilteredPoint != null) {
      return Geolocator.distanceBetween(
        previousFilteredPoint.latitude,
        previousFilteredPoint.longitude,
        displayRoutePoint.latitude,
        displayRoutePoint.longitude,
      );
    }
    return legacySegmentMeters;
  }
}
