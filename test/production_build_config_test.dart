import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('production uses the selected configurations and real inputs', () {
    if (const bool.fromEnvironment('AETRON_TEST_RELEASE_CONFIG')) {
      expect(kReleaseMode, isTrue);
    }
    expect(kDebugLocationMode, kDebugMode);
    expect(kDebugMockPlaybackMode, isFalse);
    expect(kDebugBypassAuth, isFalse);
    expect(kFieldBenchmarkMode, isFalse);
    expect(kIodGroundTruthControlsEnabled, !kReleaseMode);
    expect(kGpsFilterAlgoConfig, 'ekf4State');
    expect(kEnableTrajectoryPreprocessing, isTrue);
    expect(kEnableGnssCorrection, isTrue);
    expect(kEnableTrajectoryReconstruction, isTrue);
    expect(kTrajectoryReconstructionMethod, 'fritschCarlsonS2');
    expect(kEnableGpsQualityGate, isFalse);
    expect(kEnableTrajectoryPreprocessingShadowMode, isFalse);
    expect(kEnableGnssCorrectionShadowMode, isFalse);
    expect(kEnableTrajectoryReconstructionShadowMode, isFalse);
    expect(kEnableGpsQualityGateShadowMode, isFalse);
    expect(
      GpsSmoothingService.forActivity('walking').algorithmName,
      'caramaschi_1d_causal_adaptation_v1',
    );
    expect(
      GpsSmoothingService.forActivity('running').algorithmName,
      'adaptive_iir_speed_butterworth_v1',
    );
    expect(
      GpsSmoothingService.forActivity('cycling').algorithmName,
      'lissner_huber_causal_quality_subset_v1',
    );
  });
}
