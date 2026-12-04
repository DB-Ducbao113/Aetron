import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

typedef Json = Map<String, dynamic>;

class Fix {
  Fix(Json data)
    : time = (data['timestamp'] as num).toDouble(),
      latitude = (data['coords']['latitude'] as num).toDouble(),
      longitude = (data['coords']['longitude'] as num).toDouble(),
      accuracy = (data['coords']['accuracy'] as num?)?.toDouble(),
      altitude = (data['coords']['altitude'] as num?)?.toDouble(),
      steps = data['steps'] as int?,
      acceleration = (data['acceleration'] as num?)?.toDouble();

  final double time;
  final double latitude;
  final double longitude;
  final double? accuracy;
  final double? altitude;
  final int? steps;
  final double? acceleration;
}

double salviDistance(Fix a, Fix b) {
  double rad(double degrees) => degrees * math.pi / 180;
  final sinLat = math.sin(rad(b.latitude - a.latitude) / 2);
  final sinLon = math.sin(rad(b.longitude - a.longitude) / 2);
  final chord =
      sinLat * sinLat +
      sinLon * sinLon * math.cos(rad(a.latitude)) * math.cos(rad(b.latitude));
  return 6371 * (2 * math.atan2(math.sqrt(chord), math.sqrt(1 - chord))) * 1000;
}

// Appendix 2 selection rules expressed over forward-ordered fix indices.
Json salvi(List<Fix> fixes, {required bool withSteps}) {
  final start = fixes.indexWhere(
    (fix) =>
        fix.time >= 0 &&
        fix.time <= 120000 &&
        fix.altitude != null &&
        fix.altitude != 0 &&
        fix.accuracy! <= 15,
  );
  if (start < 0) return {'start_ms': null, 'status': 'no_lock'};
  if (fixes.length - start < 2) {
    return {'start_ms': fixes[start].time, 'status': 'too_few_fixes'};
  }

  int? stepAt(int index) {
    final value = fixes[index].steps;
    if (!withSteps || value == null) return null;
    final startCount = fixes[start].steps;
    return index >= start && startCount != null ? value - startCount : value;
  }

  final selected = <int>[];
  int? choose(int index, double windowMs) {
    final steps = stepAt(index);
    if (index > 0 &&
        steps != null &&
        steps != 0 &&
        steps == stepAt(index - 1)) {
      return null;
    }
    final now = fixes[index].time;
    final anchor = selected.isEmpty ? null : fixes[selected.last];
    var bestAccuracy = 10000.0;
    int? best;
    for (var candidate = index; candidate >= 0; candidate--) {
      final fix = fixes[candidate];
      if (now - fix.time > windowMs) break;
      final accuracy = fix.accuracy!;
      if (accuracy < 5) return candidate;
      final speed = anchor == null
          ? 0.0
          : salviDistance(fix, anchor) / ((now - anchor.time) / 1000);
      if (speed < 2 && accuracy < bestAccuracy) {
        bestAccuracy = accuracy;
        best = candidate;
      }
    }
    return best;
  }

  var distance = 0.0;
  void add(int index) {
    distance += salviDistance(fixes[selected.last], fixes[index]);
    selected.add(index);
  }

  selected.add(choose(start, 1250) ?? start);
  for (var index = start + 1; index < fixes.length; index++) {
    if (fixes[index].time - fixes[selected.last].time >= 5000) {
      final next = choose(index, 1250);
      if (next != null) add(next);
    }
  }
  final last = fixes.length - 1;
  final steps = stepAt(last);
  final live = steps != null && steps == stepAt(last - 1)
      ? distance
      : distance + salviDistance(fixes[selected.last], fixes[last]);
  if (steps == 0) {
    distance = 0;
  } else {
    final end = choose(last, 10000) ?? last;
    if (fixes[end].time != fixes[selected.last].time) add(end);
  }
  return {
    'start_ms': fixes[start].time,
    'status': 'scored',
    'live_m': live,
    'final_m': distance,
    'selected': selected,
  };
}

double runtimeDistance(Fix a, Fix b) => Geolocator.distanceBetween(
  a.latitude,
  a.longitude,
  b.latitude,
  b.longitude,
);

Json caramaschiBaseline(
  List<Fix> fixes, {
  required bool withSensors,
  bool unfiltered = false,
}) {
  var distance = 0.0;
  final retained = <int>[];
  Fix? accepted;
  Fix? previous;
  for (var index = 0; index < fixes.length; index++) {
    final fix = fixes[index];
    if (fix.time < 0) continue;
    if (!unfiltered) {
      final accuracy = fix.accuracy;
      if (accuracy == null) continue;
      final prior = previous;
      previous = fix;
      if (fix.altitude == null || accuracy > 25) continue;
      if (prior != null) {
        final seconds = (fix.time - prior.time) / 1000;
        if (seconds <= 0 || runtimeDistance(prior, fix) / seconds > 5) continue;
        if (withSensors &&
            ((fix.acceleration != null && fix.acceleration! < 0.5) ||
                (fix.steps != null && fix.steps == prior.steps))) {
          continue;
        }
      }
    }
    if (accepted != null) distance += runtimeDistance(accepted, fix);
    retained.add(index);
    accepted = fix;
  }
  return {
    'final_m': retained.length >= 2 ? distance : null,
    'retained': retained,
  };
}

List<Json> verifyGeodesic() {
  const radius = 6378137.0;
  const epsilon = 2.220446049250313e-16;
  const cases = [
    ('repeat', 48.0, 16.0, 48.0, 16.0, 0.0),
    ('meridian_1_deg', 23.0, 45.0, 24.0, 45.0, 1.0),
    ('equator_90_deg', 0.0, 0.0, 0.0, 90.0, 90.0),
    ('dateline_equator', 0.0, 179.5, 0.0, -179.5, 1.0),
    ('antipode_equator', 0.0, 0.0, 0.0, 180.0, 180.0),
    ('antipode_off_equator', 0.08, 0.0, -0.08, 180.0, 180.0),
    ('near_antipode_equator', 0.0, 0.0, 0.0, 179.999999, 179.999999),
    ('near_coincident_meridian', 0.0, 0.0, 0.000001, 0.0, 0.000001),
  ];
  return [
    for (final (name, lat1, lon1, lat2, lon2, degrees) in cases)
      () {
        final angle = degrees * math.pi / 180;
        final expected = radius * angle;
        final actual = Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
        // Bound roundoff of the short trigonometric expression using a
        // conservative 32ε budget and the inverse-sine condition number.
        final bound =
            32 *
            epsilon *
            radius /
            math.max(math.cos(angle / 2).abs(), math.sqrt(epsilon));
        expect(actual, closeTo(expected, bound), reason: name);
        return {
          'case': name,
          'coordinates_deg': [lat1, lon1, lat2, lon2],
          'spherical_reference_m': expected,
          'geolocator_m': actual.isFinite ? actual : null,
          'absolute_residual_m': actual.isFinite
              ? (actual - expected).abs()
              : null,
          'roundoff_bound_m': bound,
          'status': !actual.isFinite
              ? 'nonfinite'
              : (actual - expected).abs() <= bound
              ? 'within_bound'
              : 'outside_bound',
        };
      }(),
  ];
}

void main() {
  test('Stage 5 spherical arithmetic and isolated distance replays', () {
    final geodesic = verifyGeodesic();
    final inputs =
        jsonDecode(File(Platform.environment['WP05_INPUT']!).readAsStringSync())
            as List<dynamic>;
    final results = [
      for (final input in inputs.cast<Json>())
        () {
          final fixes = (input['fixes'] as List)
              .cast<Json>()
              .map(Fix.new)
              .toList();
          final filtered = caramaschiBaseline(fixes, withSensors: true);
          final accurateFixes = fixes
              .where((fix) => fix.accuracy != null)
              .toList();
          final qssFixes = [
            ...accurateFixes.where((fix) => fix.time < 0),
            for (final index in filtered['retained'] as List<int>) fixes[index],
          ];
          return {
            'id': input['id'],
            'salvi_steps': salvi(accurateFixes, withSteps: true),
            'salvi_gnss': salvi(accurateFixes, withSteps: false),
            'caramaschi_qss': salvi(qssFixes, withSteps: true),
            'caramaschi_sensors': filtered,
            'caramaschi_gnss': caramaschiBaseline(fixes, withSensors: false),
            'caramaschi_unfiltered': caramaschiBaseline(
              fixes,
              withSensors: false,
              unfiltered: true,
            ),
          };
        }(),
    ];
    File(
      Platform.environment['WP05_DART_OUTPUT']!,
    ).writeAsStringSync(jsonEncode({'geodesic': geodesic, 'results': results}));
  });
}
