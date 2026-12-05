import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'package:aetron_geodesic/aetron_geodesic.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'concurrent first native calls share safe WGS84 initialization',
    () async {
      final distances = await Future.wait(
        List.generate(
          8,
          (_) => Isolate.run(
            () =>
                List.generate(32, (_) => wgs84GeodesicMetres(0, 0, .5, 179.7)),
          ),
        ),
      );
      for (final values in distances) {
        for (final metres in values) {
          expect(metres, closeTo(19944127.420750458, 5e-8));
        }
      }
    },
  );
  test('pinned geopy global reference: poles/dateline/submetre/antipodes', () {
    final fixture = jsonDecode(
      File('test/fixtures/wgs84_geopy_reference.json').readAsStringSync(),
    );
    expect(fixture['rows'], hasLength(64));
    for (final row in fixture['rows']) {
      final a = (row['a'] as List).cast<num>(),
          b = (row['b'] as List).cast<num>();
      final expected = (row['metres'] as num).toDouble();
      final actual = wgs84GeodesicMetres(
        a[0].toDouble(),
        a[1].toDouble(),
        b[0].toDouble(),
        b[1].toDouble(),
      );
      // Numerical verification tolerance only; never used by source rejection.
      expect(actual, closeTo(expected, 5e-8));
    }
  });
}
