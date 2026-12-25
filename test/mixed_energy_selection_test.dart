import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/workout/domain/models/measurement_coverage_contract.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/record_calorie_calculator.dart';

final _time = DateTime.utc(2026);
final _profile = UserProfile(
  id: 'p',
  userId: 'u',
  weightKg: 74,
  heightCm: 170,
  gender: 'male',
  createdAt: _time,
  updatedAt: _time,
);
MotionCoverageSnapshot _coverage({
  bool overlap = false,
  bool reversal = false,
  bool nativeMissing = false,
  double nativeMetres = 5,
  double gpsMetres = 10,
  int nativeMs = 5000,
  int gpsMs = 10000,
}) {
  const gps = MicrosecondInterval(startUs: 0, endUs: 10000000);
  final native = MicrosecondInterval(
    startUs: overlap ? 9000000 : 10000000,
    endUs: 20000000,
  );
  return MotionCoverageSnapshot(
    elapsedActiveUs: 30000000,
    manualPausedUs: 0,
    movingIntervalsUs: [gps, native],
    stationaryIntervalsUs: [],
    movingIntervalsBySource: {
      MovingSupportSource.gpsAcceptedEdgeTicks: [gps],
      MovingSupportSource.nativePedometerGait: [native],
    },
    wallClockReversalObserved: reversal,
    hasUnsupportedAggregateSteps: false,
    partialGpsEnergySupport: (distanceMeters: gpsMetres, movingMs: gpsMs),
    nativeStepEnergySupport: nativeMissing
        ? null
        : (distanceMeters: nativeMetres, movingMs: nativeMs),
  );
}

RecordEnergyResolution _resolve(
  MotionCoverageSnapshot coverage, {
  double total = 20,
  double native = 10,
  double gps = 10,
  String activity = 'walking',
  UserProfile? profile,
}) => resolveRecordEnergy(
  profile: profile ?? _profile,
  activityType: activity,
  distanceMeters: total,
  durationSec: 30,
  movingDurationSec: 20,
  coverage: coverage,
  hasDistanceLedger: true,
  weightProvenance: WeightProvenance.userProfile,
  stepDistanceMeters: native,
  gpsDistanceMeters: gps,
);
void main() {
  for (final activity in ['walking', 'running']) {
    test('$activity partial union retains whole GPS and native support', () {
      final e = _resolve(_coverage(), activity: activity);
      expect(e.available, true);
      expect(e.partial, true);
      expect(e.selectedGps, (distanceMeters: 10.0, movingMs: 10000));
      expect(e.selectedNative, (distanceMeters: 5.0, movingMs: 5000));
      expect(e.alignment, DistanceTimeAlignment.unalignedPartialOrAggregate);
      expect(
        e.calculation.unroundedKcal,
        closeTo(
          (activity == 'walking' ? 2.8 : 3.3) * 74 * 15000 / 3600000,
          1e-12,
        ),
      );
    });
  }
  test('tiny equivalent source rounding preserves aligned selection', () {
    final e = _resolve(_coverage(nativeMetres: 10 + 1e-14, nativeMs: 10000));
    expect(e.alignment, DistanceTimeAlignment.alignedSupportedStepIntervals);
    expect(e.available, true);
  });
  test('GPS support remains usable when native evidence is missing', () {
    final e = _resolve(_coverage(nativeMissing: true));
    expect(e.available, true);
    expect(e.partial, true);
    expect(e.selectedGps, (distanceMeters: 10.0, movingMs: 10000));
    expect(e.selectedNative, isNull);
  });
  test('overlap reversal and cycling never charge a mixed union', () {
    expect(_resolve(_coverage(overlap: true)).available, false);
    expect(_resolve(_coverage(reversal: true)).available, false);
    expect(_resolve(_coverage(), activity: 'cycling').available, false);
  });
  test('invalid source ownership fails closed', () {
    for (final n in [double.nan, double.infinity, -1.0]) {
      expect(_resolve(_coverage(), native: n).available, false);
      expect(_resolve(_coverage(), gps: n).available, false);
      expect(_resolve(_coverage(), total: n).available, false);
    }
  });
  test('unsupported native time never consumes the GPS budget', () {
    final e = _resolve(_coverage(nativeMs: 25000));
    expect(e.selectedNative, isNull);
    expect(e.selectedGps, (distanceMeters: 10.0, movingMs: 10000));
  });
}
