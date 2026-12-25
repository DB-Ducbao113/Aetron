import 'package:latlong2/latlong.dart';

class GpsGapSegment {
  final LatLng start;
  final LatLng end;
  final double durationSec;

  const GpsGapSegment({
    required this.start,
    required this.end,
    required this.durationSec,
  });
}
