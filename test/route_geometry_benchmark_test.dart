import 'dart:math' as math;

import 'package:fitness_exercise_application/features/workout/presentation/utils/route_display_sanitizer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

double _deviationMeters(LatLng point, List<LatLng> measured) {
  // Local tangent plane is sufficient for test fixtures spanning < 1 km.
  final latScale = 111320.0;
  final lngScale = latScale * math.cos(point.latitude * math.pi / 180);
  var best = double.infinity;
  for (var i = 1; i < measured.length; i++) {
    final ax = (measured[i - 1].longitude - point.longitude) * lngScale;
    final ay = (measured[i - 1].latitude - point.latitude) * latScale;
    final bx = (measured[i].longitude - point.longitude) * lngScale;
    final by = (measured[i].latitude - point.latitude) * latScale;
    final dx = bx - ax;
    final dy = by - ay;
    final den = dx * dx + dy * dy;
    final t = den == 0 ? 0.0 : ((-ax * dx - ay * dy) / den).clamp(0.0, 1.0);
    best = math.min(
      best,
      math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2)),
    );
  }
  return best;
}

void main() {
  test('walking turn stays inside measured 1.4m corridor', () {
    const measured = <LatLng>[
      LatLng(10.75, 106.7),
      LatLng(10.75010, 106.7),
      LatLng(10.75020, 106.7),
      LatLng(10.75020, 106.70010),
      LatLng(10.75020, 106.70020),
    ];
    final result = smoothCurveForDisplay(
      measured,
      iterations: 2,
      maxDeviationMeters: 1.4,
    );
    final maxDeviation = result
        .map((point) => _deviationMeters(point, measured))
        .reduce(math.max);
    expect(result.first, measured.first);
    expect(result.last, measured.last);
    expect(maxDeviation, lessThanOrEqualTo(1.4));
    // Measured geometry is the reference, not asserted geographic truth.
    // ignore: avoid_print
    print(
      'synthetic_90_turn: vertices=${result.length}, max_deviation_m=${maxDeviation.toStringAsFixed(3)}',
    );
  });

  test('near U-turn remains anchored at the original reversal', () {
    const measured = <LatLng>[
      LatLng(10.75, 106.7),
      LatLng(10.7501, 106.7),
      LatLng(10.7502, 106.7),
      LatLng(10.7501, 106.70001),
      LatLng(10.75, 106.70002),
    ];
    final result = smoothCurveForDisplay(measured, maxDeviationMeters: 2.4);
    expect(result, contains(measured[2]));
    expect(result.first, measured.first);
    expect(result.last, measured.last);
  });

  test('long route stays finite and retains endpoints', () {
    final measured = List<LatLng>.generate(
      3000,
      (i) => LatLng(10.75 + i * 0.00001, 106.7 + math.sin(i / 50) * 0.0001),
    );
    final watch = Stopwatch()..start();
    final result = sanitizeRouteForDisplay(measured, activityType: 'cycling');
    watch.stop();
    expect(result.first, measured.first);
    expect(result.last, measured.last);
    expect(result, isNotEmpty);
    for (final point in result) {
      expect(point.latitude.isFinite && point.longitude.isFinite, isTrue);
    }
    // ignore: avoid_print
    print(
      'synthetic_3000_points: retained=${result.length}, elapsed_us=${watch.elapsedMicroseconds}',
    );
  });

  test('field-sized topology preserves 140 breaks and all 49 singletons', () {
    // Reproduces the reported topology only, not the unavailable field trace.
    final segments = <List<LatLng>>[];
    var cursor = 0;
    for (var i = 0; i < 140; i++) {
      final count = i < 49 ? 1 : (i < 85 ? 15 : 14);
      segments.add(
        List<LatLng>.generate(
          count,
          (j) => LatLng(10.75 + (cursor + j) * 0.0001, 106.7),
        ),
      );
      cursor += count;
    }
    expect(cursor, 1359);
    final output = refineRouteSegmentsForSavedDisplay(
      routePoints: segments.expand((s) => s).toList(),
      routeSegments: segments,
      activityType: 'cycling',
    );
    expect(output, hasLength(140));
    expect(output.where((s) => s.length == 1), hasLength(49));
    for (var i = 0; i < segments.length; i++) {
      expect(output[i].first, segments[i].first);
      expect(output[i].last, segments[i].last);
    }
  });
}
