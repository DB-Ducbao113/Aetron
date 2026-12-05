import 'package:latlong2/latlong.dart';

import 'kinematic_limits.dart';
import 'movingpandas_outlier_cleaner.dart';
import 'stay_point_segmenter.dart';
import 'trajectory_outlier_detector.dart';
import 'trajectory_sample.dart';

/// Comprehensive results and evaluation metrics emitted by batch trajectory preprocessing.
class TrajectoryPreprocessingResult {
  /// Unmodified, immutable raw input samples.
  final List<TrajectoryRawSample> rawSamples;

  /// Decorated trajectory points with diagnostic quality flags.
  final List<ProcessedTrajectoryPoint> processedPoints;

  /// Segmented partitions of the trajectory (Move, Stay, Outage).
  final List<TrajectorySegment> segments;

  /// Total count of raw input fixes.
  final int totalRawCount;

  /// Rows excluded from the normalized source view; rawSamples keeps all arrivals.
  final int duplicateTimestampCount;

  /// Number of points accepted as clean and valid.
  final int acceptedCleanCount;

  /// Number of speed spike outliers detected.
  final int speedSpikeCount;

  /// Number of acceleration spike outliers detected.
  final int accelerationSpikeCount;

  /// Number of acute heading reversal outliers detected.
  final int headingSpikeCount;

  /// Number of statistical sliding-window median outliers detected.
  final int statisticalOutlierCount;

  /// Number of low accuracy points rejected.
  final int lowAccuracyCount;

  /// Number of signal blackout outages detected (> dt_gap).
  final int signalGapCount;

  /// Number of stationary stay points detected (Zheng et al., 2009).
  final int stayPointsCount;

  /// Total duration of stationary stay points in seconds.
  final double totalStayDurationSeconds;

  /// Total valid locomotion distance in meters (excluding outages and stay drift).
  final double cleanDistanceMeters;

  /// Total raw path distance in meters (unfiltered sum of consecutive raw points).
  final double rawTotalDistanceMeters;

  /// Phantom distance accumulated during stationary periods that was eliminated.
  final double stationaryDriftEliminatedMeters;

  /// Execution runtime of the preprocessing pipeline in microseconds.
  final int executionTimeMicroseconds;

  const TrajectoryPreprocessingResult({
    required this.rawSamples,
    required this.processedPoints,
    required this.segments,
    required this.totalRawCount,
    this.duplicateTimestampCount = 0,
    required this.acceptedCleanCount,
    required this.speedSpikeCount,
    required this.accelerationSpikeCount,
    required this.headingSpikeCount,
    required this.statisticalOutlierCount,
    required this.lowAccuracyCount,
    required this.signalGapCount,
    required this.stayPointsCount,
    required this.totalStayDurationSeconds,
    required this.cleanDistanceMeters,
    required this.rawTotalDistanceMeters,
    required this.stationaryDriftEliminatedMeters,
    required this.executionTimeMicroseconds,
  });

  /// Outlier percentage in the dataset.
  double get outlierPercentage => totalRawCount > 0
      ? (totalRawCount - acceptedCleanCount) / totalRawCount * 100.0
      : 0.0;

  /// Average processing latency in microseconds per sample.
  double get latencyPerSampleUs =>
      totalRawCount > 0 ? executionTimeMicroseconds / totalRawCount : 0.0;
}

/// Offline / post-workout batch trajectory preprocessor.
///
/// Executes multi-stage preprocessing:
/// - Pass 1: causal streaming kinematic gate (WP-02.01/.02 interim).
/// - Pass 2: MovingPandas v0.23.0 `OutlierCleaner` (`v_max = 3 * Q_0.95`,
///   Graser 2019, `doi:10.1553/giscience2019_01_s54`, WP-02.06).
/// - Pass 3: stay-point segmentation (Zheng et al. 2009 / interim 02.07).
class BatchTrajectoryPreprocessor {
  final KinematicLimits limits;
  final TrajectoryOutlierDetector _detector;
  final MovingPandasOutlierCleaner _batchOutlierCleaner;
  final StayPointSegmenter _segmenter;

  BatchTrajectoryPreprocessor({required this.limits})
    : _detector = TrajectoryOutlierDetector(
        limits: limits,
        // Keep existing rounded Pass 1 policy separate from source Pass 2.
        distanceMetres: (a, b) =>
            MovingPandasOutlierCleaner.distanceMetres(a, b).roundToDouble(),
      ),
      _batchOutlierCleaner = const MovingPandasOutlierCleaner(),
      _segmenter = StayPointSegmenter(
        limits: limits,
        distanceMetres: (a, b) =>
            MovingPandasOutlierCleaner.distanceMetres(a, b).roundToDouble(),
      );

  /// Executes full batch preprocessing on an immutable sequence of raw GPS samples.
  TrajectoryPreprocessingResult process(List<TrajectoryRawSample> samples) {
    final stopwatch = Stopwatch()..start();

    if (samples.isEmpty) {
      return TrajectoryPreprocessingResult(
        rawSamples: const [],
        processedPoints: const [],
        segments: const [],
        totalRawCount: 0,
        acceptedCleanCount: 0,
        speedSpikeCount: 0,
        accelerationSpikeCount: 0,
        headingSpikeCount: 0,
        statisticalOutlierCount: 0,
        lowAccuracyCount: 0,
        signalGapCount: 0,
        stayPointsCount: 0,
        totalStayDurationSeconds: 0.0,
        cleanDistanceMeters: 0.0,
        rawTotalDistanceMeters: 0.0,
        stationaryDriftEliminatedMeters: 0.0,
        executionTimeMicroseconds: stopwatch.elapsedMicroseconds,
      );
    }

    // Aetron's explicit input adapter supplies an ordered unique trajectory,
    // choosing first arrival per epoch and preserving every raw arrival.
    // Source parity is verified on this normalized input; pandas' unstable
    // raw duplicate ordering is not emulated or claimed equivalent.
    final ordered = [for (var i = 0; i < samples.length; i++) (i, samples[i])]
      ..sort((a, b) {
        final time = a.$2.timestamp.compareTo(b.$2.timestamp);
        return time != 0 ? time : a.$1.compareTo(b.$1);
      });
    final seenTimes = <DateTime>{};
    final normalized = [
      for (final row in ordered)
        if (seenTimes.add(row.$2.timestamp.toUtc())) row.$2,
    ];

    // Pass 1: Streaming kinematic outlier detection
    final pass1Points = <ProcessedTrajectoryPoint>[];
    ProcessedTrajectoryPoint? prevAccepted;
    ProcessedTrajectoryPoint? twoAgoAccepted;
    DateTime? prevRawTime;

    var speedSpikes = 0;
    var accSpikes = 0;
    var headingSpikes = 0;
    var lowAccCount = 0;
    var signalGaps = 0;

    for (final sample in normalized) {
      double? rawDtSec;
      if (prevRawTime != null) {
        rawDtSec =
            sample.timestamp.difference(prevRawTime).inMilliseconds / 1000.0;
      }
      prevRawTime = sample.timestamp;

      final pt = _detector.evaluateStreamingPoint(
        candidate: sample,
        previousAcceptedPoint: prevAccepted,
        twoPointsAgoAccepted: twoAgoAccepted,
        rawTimeSincePreviousSampleSec: rawDtSec,
      );

      pass1Points.add(pt);

      if (pt.qualityFlags.contains(TrajectoryQualityFlag.speedSpike)) {
        speedSpikes++;
      }
      if (pt.qualityFlags.contains(TrajectoryQualityFlag.accelerationSpike)) {
        accSpikes++;
      }
      if (pt.qualityFlags.contains(TrajectoryQualityFlag.headingSpike)) {
        headingSpikes++;
      }
      if (pt.qualityFlags.contains(TrajectoryQualityFlag.lowAccuracy)) {
        lowAccCount++;
      }
      if (pt.qualityFlags.contains(TrajectoryQualityFlag.signalGap)) {
        signalGaps++;
      }

      if (pt.isAccepted) {
        twoAgoAccepted = prevAccepted;
        prevAccepted = pt;
      }
    }

    // Pass 2: MovingPandas OutlierCleaner (WP-02.06, v_max = 3 * Q_0.95).
    final pass2Points = _rebaseRetainedEdges(
      _batchOutlierCleaner.clean(pass1Points),
    );
    var statOutliers = 0;
    for (final pt in pass2Points) {
      if (pt.qualityFlags.contains(TrajectoryQualityFlag.statisticalOutlier)) {
        statOutliers++;
      }
    }

    // Filter to accepted points for stay point segmentation
    final acceptedPoints = pass2Points.where((p) => p.isAccepted).toList();

    // Pass 3: Stay-point segmentation with Aetron activity limits
    final segments = _segmenter.segmentTrajectory(acceptedPoints);

    // Compute metrics
    var stayPointsCount = 0;
    var totalStayDurationSec = 0.0;
    var cleanDistM = 0.0;
    var stationaryDriftEliminatedM = 0.0;

    for (final seg in segments) {
      if (seg.isStay) {
        stayPointsCount++;
        totalStayDurationSec += seg.durationSeconds;
        // Raw drift inside stay segment = sum of raw jumps within this stay cluster
        for (var i = 1; i < seg.points.length; i++) {
          stationaryDriftEliminatedM += seg.points[i].segmentDistanceMeters;
        }
      } else if (seg.isMove) {
        cleanDistM += seg.distanceMeters;
      }
    }

    // Calculate raw total distance (sum of all consecutive raw sample displacements)
    var rawDistM = 0.0;
    final distanceCalc = MovingPandasOutlierCleaner.distanceMetres;
    for (var i = 1; i < samples.length; i++) {
      rawDistM += distanceCalc(
        samples[i - 1].point,
        samples[i].point,
      ).roundToDouble();
    }

    final acceptedCleanCount = pass2Points
        .where((p) => p.isAccepted && !p.isOutlier)
        .length;

    stopwatch.stop();

    return TrajectoryPreprocessingResult(
      rawSamples: List<TrajectoryRawSample>.unmodifiable(samples),
      processedPoints: List<ProcessedTrajectoryPoint>.unmodifiable(pass2Points),
      segments: List<TrajectorySegment>.unmodifiable(segments),
      totalRawCount: samples.length,
      duplicateTimestampCount: samples.length - normalized.length,
      acceptedCleanCount: acceptedCleanCount,
      speedSpikeCount: speedSpikes,
      accelerationSpikeCount: accSpikes,
      headingSpikeCount: headingSpikes,
      statisticalOutlierCount: statOutliers,
      lowAccuracyCount: lowAccCount,
      signalGapCount: signalGaps,
      stayPointsCount: stayPointsCount,
      totalStayDurationSeconds: totalStayDurationSec,
      cleanDistanceMeters: cleanDistM,
      rawTotalDistanceMeters: rawDistM,
      stationaryDriftEliminatedMeters: stationaryDriftEliminatedM,
      executionTimeMicroseconds: stopwatch.elapsedMicroseconds,
    );
  }

  // Repair removed-predecessor edges and metadata that depends on those edges.
  // Unaffected Pass 1 values, seed semantics and admission flags are preserved.
  List<ProcessedTrajectoryPoint> _rebaseRetainedEdges(
    List<ProcessedTrajectoryPoint> points,
  ) {
    final result = <ProcessedTrajectoryPoint>[];
    ProcessedTrajectoryPoint? previous;
    var pendingGap = false, removed = false, changedPredecessor = false;
    const bearing = Distance();
    for (final point in points) {
      pendingGap = pendingGap || point.isGapRecovery;
      if (!point.isAccepted) {
        removed =
            removed ||
            point.qualityFlags.contains(
              TrajectoryQualityFlag.statisticalOutlier,
            );
        result.add(point);
        continue;
      }
      if (previous == null ||
          (!removed &&
              !changedPredecessor &&
              (!pendingGap || point.isGapRecovery))) {
        result.add(point);
        previous = point;
        pendingGap = false;
        removed = false;
        continue;
      }
      final dt =
          point.timestamp.difference(previous.timestamp).inMilliseconds /
          1000.0;
      final gap = pendingGap || dt > limits.outageGapThresholdSeconds;
      final distance = MovingPandasOutlierCleaner.distanceMetres(
        previous.point,
        point.point,
      ).roundToDouble();
      var speed = point.rawSample.sensorSpeedMs ?? 0.0;
      if (!gap && dt > 0.05) speed = distance / dt;
      final canAccelerate =
          !gap &&
          (!previous.isGapRecovery || previous.impliedSpeedMs > 0) &&
          dt > 0.1;
      final flags = {...point.qualityFlags};
      if (gap) {
        flags.add(TrajectoryQualityFlag.signalGap);
        flags.remove(TrajectoryQualityFlag.clean);
      }
      final rebuilt = ProcessedTrajectoryPoint(
        rawSample: point.rawSample,
        qualityFlags: flags,
        segmentDistanceMeters: distance,
        timeDeltaSec: dt,
        impliedSpeedMs: speed,
        impliedAccelerationMs2: canAccelerate
            ? (speed - previous.impliedSpeedMs).abs() / dt
            : 0,
        forwardBearingDeg: gap
            ? point.rawSample.sensorHeadingDeg
            : distance > 0.1
            ? bearing.bearing(previous.point, point.point)
            : previous.forwardBearingDeg,
        isAccepted: true,
        isGapRecovery: gap,
      );
      changedPredecessor =
          rebuilt.impliedSpeedMs != point.impliedSpeedMs ||
          rebuilt.forwardBearingDeg != point.forwardBearingDeg ||
          rebuilt.isGapRecovery != point.isGapRecovery;
      result.add(rebuilt);
      previous = rebuilt;
      pendingGap = false;
      removed = false;
    }
    return result;
  }
}
