import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/movingpandas_outlier_cleaner.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final origin = DateTime.utc(2026, 12, 5, 10, 0, 0);

  ProcessedTrajectoryPoint pt(int index, DateTime ts, double lat, double lng, {bool isAccepted = true}) {
    return ProcessedTrajectoryPoint(
      rawSample: TrajectoryRawSample(
        index: index,
        timestamp: ts,
        point: LatLng(lat, lng),
        accuracyMeters: 5.0,
      ),
      qualityFlags: isAccepted ? {TrajectoryQualityFlag.clean} : {TrajectoryQualityFlag.lowAccuracy},
      segmentDistanceMeters: 0.0,
      timeDeltaSec: 1.0,
      impliedSpeedMs: 0.0,
      impliedAccelerationMs2: 0.0,
      isAccepted: isAccepted,
    );
  }

  group('WP-02.06 MovingPandas OutlierCleaner', () {
    test('reproduces exact MovingPandas v0.23.0 test_outlier_cleaner vectors', () {
      const route = [
        (41.1451, -8.5829),
        (41.1464, -8.5843),
        (41.1458, -8.6108),
        (41.1464, -8.6100),
        (41.1468, -8.6090),
        (41.1470, -8.6089),
        (41.1487, -8.5860),
        (41.1492, -8.5872),
        (41.1489, -8.5882),
      ];
      final points = [
        for (var i = 0; i < route.length; i++)
          pt(i, origin.add(Duration(seconds: 15 * i)), route[i].$1, route[i].$2),
      ];

      final cleaned100Kmh = MovingPandasOutlierCleaner(
        vMaxMs: 100.0 / 3.6,
      ).clean(points);
      final kept100Kmh = [
        for (var i = 0; i < cleaned100Kmh.length; i++)
          if (cleaned100Kmh[i].isAccepted) i,
      ];
      expect(kept100Kmh, equals([0, 1, 6, 7, 8]));
      for (final dropped in [2, 3, 4, 5]) {
        expect(
          cleaned100Kmh[dropped].qualityFlags.contains(
            TrajectoryQualityFlag.statisticalOutlier,
          ),
          isTrue,
        );
      }

      // Source fallback when <= 1 points remain keeps all points intact
      final cleanedStrict = const MovingPandasOutlierCleaner(
        vMaxMs: 0.001,
      ).clean(points);
      expect(cleanedStrict.where((p) => p.isAccepted).length, equals(9));
    });

    test('default 3 * Q_0.95 cleaner flags a gross jump while keeping normal walking samples', () {
      // 45 straight points at ~1.33 m/s so 95th percentile stays ~1.33 m/s (<4 m/s cutoff)
      final points = <ProcessedTrajectoryPoint>[
        for (var i = 0; i < 45; i++)
          pt(i, origin.add(Duration(seconds: i)), 10.7790 + i * 0.000012, 106.6970),
      ];
      // Inject a 60 m East jump at index 22 (1s later -> ~60 m/s >> 3 * Q_0.95)
      points[22] = pt(
        22,
        origin.add(const Duration(seconds: 22)),
        10.7790 + 22 * 0.000012,
        106.69755,
      );

      final cleaned = const MovingPandasOutlierCleaner().clean(points);
      expect(cleaned[22].isAccepted, isFalse);
      expect(
        cleaned[22].qualityFlags.contains(TrajectoryQualityFlag.statisticalOutlier),
        isTrue,
      );
      expect(cleaned[21].isAccepted, isTrue);
      expect(cleaned[23].isAccepted, isTrue);
    });

    test('BatchTrajectoryPreprocessor uses MovingPandas Pass 2 cleanly with stay segmentation', () {
      final batch = BatchTrajectoryPreprocessor(limits: KinematicLimits.walking());
      final samples = <TrajectoryRawSample>[
        for (var i = 0; i < 30; i++)
          TrajectoryRawSample(
            index: i,
            timestamp: origin.add(Duration(seconds: i)),
            point: LatLng(10.7790 + i * 0.000012, 106.6970),
            accuracyMeters: 4.0,
          ),
      ];
      final res = batch.process(samples);
      expect(res.totalRawCount, equals(30));
      expect(res.acceptedCleanCount, equals(30));
      expect(res.statisticalOutlierCount, equals(0));
    });
  });
}
