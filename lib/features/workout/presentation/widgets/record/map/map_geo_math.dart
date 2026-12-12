import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const double kAetronMaxMercatorLat = 85.05112878;
const double _kCompactSpanDegrees = 0.0005;
const LatLng _kSafeFallbackOrigin = LatLng(10.7769, 106.7009);

bool isValidMapLatLng(LatLng? point) {
  if (point == null) {
    return false;
  }
  return point.latitude.isFinite &&
      point.longitude.isFinite &&
      point.latitude >= -90.0 &&
      point.latitude <= 90.0 &&
      point.longitude >= -180.0 &&
      point.longitude <= 180.0;
}

LatLng clampMercatorLatLng(LatLng point) {
  final safeLat = point.latitude
      .clamp(-kAetronMaxMercatorLat, kAetronMaxMercatorLat)
      .toDouble();
  final safeLng = point.longitude.clamp(-180.0, 180.0).toDouble();
  return LatLng(safeLat, safeLng);
}

List<LatLng> cloneValidMapLatLngs(List<LatLng> points) {
  final result = <LatLng>[];
  for (final point in points) {
    if (isValidMapLatLng(point)) {
      result.add(LatLng(point.latitude, point.longitude));
    }
  }
  return List<LatLng>.unmodifiable(result);
}

bool areMapPointListsEqual(List<LatLng> a, List<LatLng> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i].latitude != b[i].latitude || a[i].longitude != b[i].longitude) {
      return false;
    }
  }
  return true;
}

bool areMapSegmentListsEqual(List<List<LatLng>> a, List<List<LatLng>> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (!areMapPointListsEqual(a[i], b[i])) {
      return false;
    }
  }
  return true;
}

double resolveSafeMapZoom(
  double zoom, {
  required double minZoom,
  required double maxZoom,
  required double fallback,
}) {
  final source = zoom.isFinite ? zoom : fallback;
  if (!source.isFinite) {
    return minZoom;
  }
  return source.clamp(minZoom, maxZoom).toDouble();
}

bool isCompactMapRouteSpan(List<LatLng> points) {
  final valid = cloneValidMapLatLngs(points);
  if (valid.length < 2) {
    return true;
  }
  var minLat = valid.first.latitude;
  var maxLat = valid.first.latitude;
  var minLng = valid.first.longitude;
  var maxLng = valid.first.longitude;
  for (final point in valid) {
    if (point.latitude < minLat) minLat = point.latitude;
    if (point.latitude > maxLat) maxLat = point.latitude;
    if (point.longitude < minLng) minLng = point.longitude;
    if (point.longitude > maxLng) maxLng = point.longitude;
  }
  return (maxLat - minLat) < _kCompactSpanDegrees &&
      (maxLng - minLng) < _kCompactSpanDegrees;
}

LatLng computeVisualCameraTarget(
  LatLng rawTarget,
  double zoom, {
  required double verticalOffsetPx,
  required LatLng fallbackCenter,
}) {
  final safeFallback = isValidMapLatLng(fallbackCenter)
      ? clampMercatorLatLng(fallbackCenter)
      : _kSafeFallbackOrigin;
  final baseTarget = isValidMapLatLng(rawTarget)
      ? clampMercatorLatLng(rawTarget)
      : safeFallback;
  if (!verticalOffsetPx.isFinite || verticalOffsetPx == 0.0) {
    return baseTarget;
  }
  final safeZoom = resolveSafeMapZoom(
    zoom,
    minZoom: 4.0,
    maxZoom: 22.0,
    fallback: 17.8,
  );
  final latRad = baseTarget.latitude * (math.pi / 180.0);
  final rawCos = math.cos(latRad).abs();
  if (!rawCos.isFinite) {
    return baseTarget;
  }
  final cosLat = rawCos.clamp(0.08, 1.0).toDouble();
  final worldPx = 256.0 * math.pow(2.0, safeZoom).toDouble();
  if (!worldPx.isFinite || worldPx <= 0.0) {
    return baseTarget;
  }
  final deltaLat = (verticalOffsetPx * 360.0 * cosLat) / worldPx;
  if (!deltaLat.isFinite) {
    return baseTarget;
  }
  final shiftedLat = (baseTarget.latitude - deltaLat)
      .clamp(-kAetronMaxMercatorLat, kAetronMaxMercatorLat)
      .toDouble();
  return LatLng(shiftedLat, baseTarget.longitude);
}
