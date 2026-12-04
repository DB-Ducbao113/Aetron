import 'dart:convert';
import 'dart:io';

import 'package:fitness_exercise_application/features/workout/data/local/schema/local_workout.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final savedReplayPath = Platform.environment['AETRON_ROUTE_REPLAY_RESULTS'];

  test(
    'local cache codec on public GPS replay output',
    () {
      final report =
          jsonDecode(File(savedReplayPath!).readAsStringSync()) as Map;
      final sessions = report['sessions'] as List;
      final referencePath = Platform.environment['AETRON_GOOGLE_POLYLINE_JSON'];
      final reference = referencePath == null
          ? null
          : jsonDecode(File(referencePath).readAsStringSync()) as Map;
      const distance = Distance(roundResult: false);
      final date = DateTime.utc(2026);
      var points = 0;
      var originalBytes = 0;
      var storedBytes = 0;
      var maxErrorMeters = 0.0;
      for (final session in sessions) {
        final route =
            session['worker_input']['workout']['filtered_route_json'] as List;
        final original = jsonEncode(route);
        final cache = LocalWorkout()
          ..sessionId = session['session'] as String
          ..userId = 'public_benchmark'
          ..activityType = report['activity'] as String
          ..startedAt = date
          ..endedAt = date
          ..createdAt = date;
        cache.cacheConfirmedFilteredRoute(original);
        if (reference != null) {
          final encodedSegments = reference[cache.sessionId];
          expect(encodedSegments, isA<List>());
          final expectedCache = 'polyline6:${jsonEncode(encodedSegments)}';
          expect(
            cache.filteredRouteJson,
            expectedCache.length < original.length ? expectedCache : original,
            reason: cache.sessionId,
          );
        }
        originalBytes += utf8.encode(original).length;
        storedBytes += utf8.encode(cache.filteredRouteJson).length;
        final restored = jsonDecode(cache.toEntity().filteredRouteJson) as List;
        expect(restored.length, route.length);
        for (var i = 0; i < route.length; i++) {
          final from = route[i] as List;
          final to = restored[i] as List;
          expect(to.length, from.length);
          points += from.length;
          for (var j = 0; j < from.length; j++) {
            final error = distance.as(
              LengthUnit.Meter,
              _latLng(from[j]),
              _latLng(to[j]),
            );
            if (error > maxErrorMeters) maxErrorMeters = error;
          }
        }
      }
      expect(points, isPositive);
      expect(storedBytes, lessThan(originalBytes));
      expect(maxErrorMeters, lessThan(0.08));
      stdout.writeln(
        jsonEncode({
          'sessions': sessions.length,
          'points': points,
          'original_bytes': originalBytes,
          'cached_bytes': storedBytes,
          'maximum_position_error_m': maxErrorMeters,
          if (reference != null) 'google_reference_sessions': reference.length,
        }),
      );
    },
    skip: savedReplayPath == null,
    tags: 'external-data',
  );
}

LatLng _latLng(Map point) =>
    LatLng((point['lat'] as num).toDouble(), (point['lng'] as num).toDouble());
