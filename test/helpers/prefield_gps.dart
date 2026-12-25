import 'dart:math' as math;

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

typedef SyntheticGpsCase = ({
  String name,
  String activity,
  List<Map<String, dynamic>> events,
  double referenceMeters,
});

/// Deterministic verification inputs, never physical accuracy evidence.
List<SyntheticGpsCase> prefieldGpsCases({bool includeLong = false}) {
  const distance = Distance(roundResult: false);
  final cases = <SyntheticGpsCase>[];
  for (final (activity, speed) in [
    ('Walking', 1.4),
    ('Running', 3.0),
    ('Cycling', 6.0),
  ]) {
    for (final name in [
      'straight',
      'turns',
      'acceleration',
      'stationary_drift',
      'noise',
      'timing_spike_gap_pause',
      if (includeLong) 'long_2h',
    ]) {
      final random = math.Random(42);
      var truth = const LatLng(10, 106);
      var reference = 0.0;
      var ms = 100;
      final count = name == 'long_2h' ? 7200 : 90;
      final events = <Map<String, dynamic>>[
        {'kind': 'start_gps', 'receipt_ms': 0},
      ];
      for (var i = 0; i <= count; i++) {
        final dtMs = name == 'timing_spike_gap_pause'
            ? [500, 1500, 1000][i % 3]
            : 1000;
        if (i > 0) ms += dtMs;
        final paused = name == 'timing_spike_gap_pause' && i >= 60 && i < 65;
        final speedNow = name == 'stationary_drift'
            ? 0.0
            : name == 'acceleration'
            ? speed *
                  (i < 30
                      ? i / 30
                      : i > 60
                      ? (90 - i) / 30
                      : 1)
            : speed;
        final bearing = name == 'turns'
            ? (i < 30
                  ? 0.0
                  : i < 40
                  ? (i - 30) * 9.0
                  : i < 60
                  ? 90.0
                  : 270.0)
            : 0.0;
        if (i > 0) {
          final meters = speedNow * dtMs / 1000;
          final previous = truth;
          truth = distance.offset(truth, meters, bearing);
          // Reference is the known noise-free geometry, using the same
          // distance convention as the official ledger (not filter output).
          if (!paused) {
            reference += Geolocator.distanceBetween(
              previous.latitude,
              previous.longitude,
              truth.latitude,
              truth.longitude,
            );
          }
        }
        if (name == 'timing_spike_gap_pause' && (i == 60 || i == 65)) {
          events.add({
            'kind': i == 60 ? 'pause' : 'resume',
            'receipt_ms': ms - 1,
          });
        }
        if (!(name == 'timing_spike_gap_pause' && i >= 40 && i <= 48)) {
          final noise = name == 'noise'
              ? 1.5
              : name == 'stationary_drift'
              ? 0.8
              : 0.0;
          var observed = distance.offset(
            truth,
            random.nextDouble() * noise,
            random.nextDouble() * 360,
          );
          if (name == 'timing_spike_gap_pause' && i == 20) {
            observed = distance.offset(truth, 300, 90);
          }
          final row = <String, dynamic>{
            'kind': 'gps',
            'receipt_ms': ms,
            'capture_ms': ms,
            'lat': observed.latitude,
            'lon': observed.longitude,
            'hacc_m': 3.0,
            'speed_ms': speedNow,
            'speed_accuracy_ms': 0.5,
            'truth_lat': truth.latitude,
            'truth_lon': truth.longitude,
            'truth_speed': speedNow,
            'truth_heading': bearing,
          };
          events.add(row);
          if (name == 'timing_spike_gap_pause' && i == 15) {
            events.add({...row, 'receipt_ms': ms + 1, 'duplicate': true});
            events.add({
              ...row,
              'receipt_ms': ms + 2,
              'capture_ms': ms - 1000,
              'unordered': true,
            });
            events.add({
              ...row,
              'receipt_ms': ms + 3,
              'capture_ms': ms - 10000,
              'delayed': true,
            });
          }
        }
      }
      events.add({'kind': 'stop', 'receipt_ms': ms + 100});
      cases.add((
        name: name,
        activity: activity,
        events: events,
        referenceMeters: reference,
      ));
    }
  }
  return cases;
}
