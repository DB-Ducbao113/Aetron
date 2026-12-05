import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/batch_trajectory_preprocessor.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/movingpandas_outlier_cleaner.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/trajectory_sample.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const metresPerDegree = 111319.49079327357;
final origin = DateTime.utc(2026, 12, 5);

TrajectoryRawSample sample(int index, int phaseMs, double metres) =>
    TrajectoryRawSample(
      index: index,
      timestamp: origin.add(Duration(milliseconds: phaseMs)),
      point: LatLng(0, metres / metresPerDegree),
      accuracyMeters: 4,
    );

void main() {
  test('author retains sub-half-metre cadence and final small excursion', () {
    final rows = [
      for (var i = 0; i < 23; i++)
        sample(i, i * 1000, i == 22 ? 21 * .4 + 1.1 : i * .4),
    ];
    final r = BatchTrajectoryPreprocessor(
      limits: KinematicLimits.walking(),
    ).process(rows);
    expect(
      r.speedSpikeCount + r.accelerationSpikeCount + r.headingSpikeCount,
      0,
    );
    expect(r.acceptedCleanCount, 23);
  });

  test('clean distance uses retained endpoints', () {
    final rows = [
      for (var i = 0; i < 45; i++)
        sample(i, i * 1000, i * 2.0 + (i == 22 ? 6.0 : (i == 23 ? 1.0 : 0.0))),
    ];
    final r = BatchTrajectoryPreprocessor(
      limits: KinematicLimits.cycling(),
    ).process(rows);
    expect(
      r.speedSpikeCount + r.accelerationSpikeCount + r.headingSpikeCount,
      0,
    );
    expect(r.statisticalOutlierCount, 1);
    expect(r.processedPoints[22].isAccepted, false);
    expect(r.processedPoints[23].isAccepted, true);
    expect(r.stayPointsCount, 0);
    expect(r.cleanDistanceMeters, closeTo(88.0, 0.001));
    expect(r.processedPoints[23].segmentDistanceMeters, 5);
    expect(r.processedPoints[23].timeDeltaSec, 2);
    expect(r.processedPoints[23].impliedSpeedMs, 2.5);
  });

  test('a removed recovery fix leaves an outage boundary on the next fix', () {
    final rows = [
      for (var i = 0; i < 80; i++)
        if (i < 24)
          sample(i, i * 1000, i * 2.0)
        else if (i == 24)
          sample(i, 29000, 83.0)
        else if (i == 25)
          sample(i, 31000, 62.0)
        else
          sample(i, (i + 7) * 1000, (i + 6) * 2.0),
    ];
    rows[26] = sample(26, 33000, 64.0);
    rows[27] = sample(27, 34000, 66.0);
    final r = BatchTrajectoryPreprocessor(
      limits: KinematicLimits.cycling(),
    ).process(rows);
    expect(r.signalGapCount, 1);
    expect(r.statisticalOutlierCount, 1);
    expect(r.processedPoints[24].isAccepted, false);
    expect(r.processedPoints[24].isGapRecovery, true);
    expect(r.processedPoints[25].isAccepted, true);
    expect(r.segments.where((s) => s.isOutage).length, 1);
  });

  test('batch chain preserves global inverse support through segmentation', () {
    final result =
        BatchTrajectoryPreprocessor(limits: KinematicLimits.walking()).process([
          sample(0, 0, 0),
          TrajectoryRawSample(
            index: 1,
            timestamp: origin.add(const Duration(milliseconds: 30)),
            point: const LatLng(0.5, 179.7),
            accuracyMeters: 4,
          ),
        ]);
    expect(result.acceptedCleanCount, 2);
    expect(result.cleanDistanceMeters.isFinite, isTrue);
  });

  test('successors inherit repaired bearing and predecessor speed', () {
    final rows = [
      for (var i = 0; i < 60; i++)
        sample(
          i,
          i * 1000,
          i == 22
              ? 50.0
              : (i == 23 || i == 24)
              ? 47.0
              : i * 2.0,
        ),
    ];
    final r = BatchTrajectoryPreprocessor(
      limits: KinematicLimits.cycling(),
    ).process(rows);
    expect(r.processedPoints[22].isAccepted, false);
    expect(r.processedPoints[23].forwardBearingDeg, 90.0);
    expect(r.processedPoints[24].segmentDistanceMeters, 0.0);
    expect(r.processedPoints[24].forwardBearingDeg, 90.0);
    expect(r.processedPoints[24].impliedAccelerationMs2, 2.5);
    expect(r.processedPoints[25].impliedAccelerationMs2, 3.0);
  });

  test('source geodesic converges on nearly antipodal locations', () {
    ProcessedTrajectoryPoint point(int id, int t, double lat, double lon) =>
        ProcessedTrajectoryPoint(
          rawSample: TrajectoryRawSample(
            index: id,
            timestamp: origin.add(Duration(seconds: t)),
            point: LatLng(lat, lon),
            accuracyMeters: 4,
          ),
          qualityFlags: {TrajectoryQualityFlag.clean},
          segmentDistanceMeters: 0,
          timeDeltaSec: 0,
          impliedSpeedMs: 0,
          impliedAccelerationMs2: 0,
          isAccepted: true,
        );
    final result = const MovingPandasOutlierCleaner().clean([
      point(0, 0, 0, 0),
      point(1, 1900000, 0.5, 179.7),
    ]);
    expect(result.where((p) => p.isAccepted).length, 2);
  });

  test('explicit Aetron normalized view sorts and keeps first arrival', () {
    final rows = [
      sample(0, 1000, 1),
      sample(1, 0, 0),
      sample(2, 1000, 1.5),
      sample(3, 2000, 2),
    ];
    final r = BatchTrajectoryPreprocessor(
      limits: KinematicLimits.walking(),
    ).process(rows);
    expect(r.rawSamples.map((s) => s.index), [0, 1, 2, 3]);
    expect(r.duplicateTimestampCount, 1);
    expect(
      r.processedPoints
          .where((p) => p.isAccepted)
          .map((p) => p.rawSample.index),
      [1, 0, 3],
    );
  });
}
