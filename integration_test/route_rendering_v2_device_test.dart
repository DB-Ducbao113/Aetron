import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:fitness_exercise_application/features/workout/presentation/widgets/record/tracking_map_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:latlong2/latlong.dart';

// Offline synthetic render-only workload. No account, backend or GPS service.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('field-sized route zoom and append on the device renderer', (
    tester,
  ) async {
    final controller = MapController();
    var cursor = 0;
    final segments = List<List<LatLng>>.generate(140, (i) {
      final count = i < 49 ? 1 : (i < 85 ? 15 : 14);
      return List.generate(count, (j) {
        final k = cursor++;
        return LatLng(10.75 + k * .000045, 106.7 + math.sin(k / 4) * .00012);
      });
    });
    expect(cursor, 1359);
    final update = ValueNotifier<int>(0);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<int>(
            valueListenable: update,
            builder: (context, _, _) => FlutterMap(
              mapController: controller,
              options: MapOptions(
                initialCenter: segments[95].first,
                initialZoom: 18,
              ),
              children: [
                AetronRoutePolylineLayer(
                  routePoints: const [],
                  routeSegments: segments,
                  activityType: 'cycling',
                  mapType: AppMapType.streets,
                  isDark: true,
                  coreWidth: 4.8,
                  lite: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final frames = <FrameTiming>[];
    void record(List<FrameTiming> values) => frames.addAll(values);
    binding.addTimingsCallback(record);
    try {
      for (var i = 0; i < 36; i++) {
        final zoom = 12.0 + (i % 11);
        controller.move(segments[95].first, zoom);
        if (i % 3 == 0) {
          final p = segments.last.last;
          segments.last.add(LatLng(p.latitude + .000045, p.longitude + .00001));
          update.value++;
        }
        await tester.pump(const Duration(milliseconds: 40));
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();
      await Future<void>.delayed(const Duration(seconds: 2));
    } finally {
      binding.removeTimingsCallback(record);
    }
    expect(find.byType(PolylineLayer), findsOneWidget);
    expect(frames, isNotEmpty);
    Map<String, double> stats(List<int> values) {
      values.sort();
      return {
        'p50_ms': values[(values.length - 1) ~/ 2] / 1000,
        'p95_ms': values[((values.length - 1) * .95).ceil()] / 1000,
        'max_ms': values.last / 1000,
      };
    }

    // ignore: avoid_print
    print(
      'ROUTE_DEVICE_FRAMES ${jsonEncode({'count': frames.length, 'build': stats(frames.map((f) => f.buildDuration.inMicroseconds).toList()), 'raster': stats(frames.map((f) => f.rasterDuration.inMicroseconds).toList()), 'span': stats(frames.map((f) => f.totalSpan.inMicroseconds).toList())})}',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    update.dispose();
    controller.dispose();
  });
}
