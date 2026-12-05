import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  test('client Haversine matches independently calculated spherical arcs', () {
    final fixture =
        jsonDecode(
              File(
                'test/fixtures/adaptive_haversine_vectors.json',
              ).readAsStringSync(),
            )
            as Map<String, dynamic>;
    expect(fixture['radius_m'], 6378137);
    for (final row in fixture['vectors'] as List) {
      final start = row['start'] as List;
      final end = row['end'] as List;
      final meters = Geolocator.distanceBetween(
        (start[0] as num).toDouble(),
        (start[1] as num).toDouble(),
        (end[0] as num).toDouble(),
        (end[1] as num).toDouble(),
      );
      expect(
        meters,
        closeTo(row['meters'] as num, row['tolerance_m'] as num),
        reason: row['id'] as String,
      );
    }
  });
}
