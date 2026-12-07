import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('a 20m segment gap stays a dashed inference, never a solid edge', () {
    const before = <LatLng>[LatLng(10, 106), LatLng(10.0001, 106)];
    const after = <LatLng>[LatLng(10.00028, 106), LatLng(10.00038, 106)];

    final lines = buildAetronRoutePolylines(
      segments: [before, after],
      mapType: AppMapType.streets,
      isDark: true,
    );

    // Two dashed strokes followed by four Glassline layers per measured segment.
    expect(lines, hasLength(10));
    expect(lines[0].points, [before.last, after.first]);
    expect(lines[1].points, [before.last, after.first]);
    for (final line in lines.skip(2).take(4)) {
      expect(line.points, before);
    }
    for (final line in lines.skip(6)) {
      expect(line.points, after);
    }
  });

  test(
    'singleton is preserved as a gap anchor without a fabricated ribbon',
    () {
      const measured = <LatLng>[LatLng(10, 106), LatLng(10.0001, 106)];
      const isolated = LatLng(10.00028, 106);
      final lines = buildAetronRoutePolylines(
        segments: [
          measured,
          [isolated],
        ],
        mapType: AppMapType.streets,
        isDark: true,
      );

      expect(lines, hasLength(6));
      expect(lines[0].points, [measured.last, isolated]);
      expect(lines[1].points, [measured.last, isolated]);
      for (final line in lines.skip(2)) {
        expect(line.points, measured);
      }
    },
  );
}
