part of '../../uliss_pdr_outage_benchmark_test.dart';

const _membership = 'docs/research/wp14_uliss_membership_20261201.json';
const _membershipSha =
    '2fb050528233ddcb783fba85fd027dc75f9943777451539c9eac3e2c90613330';
typedef _Window = ({int start, int end, List<int> hidden});
typedef _WindowOutput = ({
  Map<String, List<_Local?>> positions,
  List<double?> stepMeters,
  int? recoveryDelay,
  bool? sameRecoveryState,
  int zeroCadenceBins,
});

void _registerFixedFusionReplay(String dataset, String pvt) {
  test('WP-14 approved 28-window projection and matched scoring', () {
    final bytes = File(_membership).readAsBytesSync();
    expect(sha256.convert(bytes).toString(), _membershipSha);
    final membership =
        (jsonDecode(utf8.decode(bytes)) as Map)['membership'] as List<dynamic>;
    expect(
      membership.map((row) => (row as Map)['session']),
      List.generate(6, (i) => 'TEST_0${i + 1}'),
    );
    final output = <Map<String, Object?>>[];
    for (final row in membership.cast<Map>()) {
      final session = row['session'] as String;
      final participant = row['participant_group'] as String;
      final base = '$dataset/$participant/$session';
      final windows = [
        for (final w in (row['windows'] as List).cast<Map>())
          (
            start: w['start_gps_tow_us'] as int,
            end: w['end_gps_tow_us'] as int,
            hidden: (w['hidden_gnss_times_us'] as List).cast<int>(),
          ),
      ];
      final fixes = [
        for (final row in readUlissNumericRows(File('$pvt/$session.csv')))
          (
            time: (row[0] * 1000).round(),
            point: LatLng(row[1], row[2]),
            accuracy: row[3],
          ),
      ];
      final visible = _projectObservations(fixes, windows);
      // The candidate takes a masked observation stream. It has no reference
      // argument and never receives the excluded GNSS tuples.
      final predictions = _inferFixed(
        visible: visible,
        acceleration: readUlissAcceleration(
          File('$base/raw_measurement/acceleration.csv'),
        ),
        angularRate: readUlissAcceleration(
          File('$base/raw_measurement/rotation.csv'),
        ),
        clocks: windows.map((w) => (start: w.start, end: w.end)).toList(),
        heightCm: participant == 'S1' ? 166 : 180,
      );

      // Load reference positions through a separate read-only score path,
      // after all inference for this recording is complete.
      final reference = [
        for (final row in readUlissNumericRows(
          File('$base/ground_truth/gt_trajectory.csv'),
        ))
          (
            time: (row[1] * _second).round(),
            point: (east: row[3], north: row[2]),
          ),
      ];
      for (var i = 0; i < windows.length; i++) {
        final window = windows[i];
        final prediction = predictions[i];
        final origin = _referenceAt(reference, window.start);
        final truth = [
          for (var j = 1; j <= _gapSeconds; j++)
            _delta(_referenceAt(reference, window.start + j * _second), origin),
        ];
        final matchedTimes = {
          for (var j = 0; j < _gapSeconds; j++)
            if ([
              'constant_velocity',
              'aetron_pdr_imu',
              'pdr_gyro_heading',
            ].every((arm) => prediction.positions[arm]![j] != null))
              j,
        };
        final truePath = _pathLength(truth);
        final scalar = prediction.stepMeters;
        output.add({
          'session': session,
          'participant_group': participant,
          'start_gps_tow_us': window.start,
          'end_gps_tow_us': window.end,
          'hidden_gnss': window.hidden.length,
          'reference_epochs': truth.length,
          'common_position_epochs': matchedTimes.length,
          'reference_gap_m': truePath,
          'gnss_return_delay_capture_us': prediction.recoveryDelay,
          'gnss_and_pdr_recovery_same_state': prediction.sameRecoveryState,
          'zero_cadence_bins': prediction.zeroCadenceBins,
          'arms': {
            for (final entry in prediction.positions.entries)
              entry.key: _scorePositions(entry.value, truth, matchedTimes),
            'step_only': {
              'position_n': 0,
              'scalar_n': scalar.whereType<double>().length,
              'signed_distance_error_m': scalar.any((x) => x == null)
                  ? null
                  : scalar.whereType<double>().fold<double>(
                          0,
                          (sum, meters) => sum + meters,
                        ) -
                        truePath,
            },
          },
        });
      }
    }
    expect(output.length, 28);
    expect(
      output.fold(0, (n, row) => n + (row['reference_epochs'] as int)),
      280,
    );
    File(
      Platform.environment['AETRON_WP14_ULISS_OUTPUT']!,
    ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(output));
  }, tags: 'external-data');
}

List<_Fix> _projectObservations(List<_Fix> fixes, List<_Window> windows) {
  for (final window in windows) {
    expect(window.end - window.start, _gapSeconds * _second);
    expect(fixes.where((f) => f.time == window.start), hasLength(1));
    expect(
      fixes
          .where((f) => f.time > window.start && f.time <= window.end)
          .map((f) => f.time),
      window.hidden,
    );
  }
  return fixes
      .where(
        (fix) => !windows.any((w) => fix.time > w.start && fix.time <= w.end),
      )
      .toList(growable: false);
}

List<_WindowOutput> _inferFixed({
  required List<_Fix> visible,
  required List<UlissAcceleration> acceleration,
  required List<UlissAcceleration> angularRate,
  required List<({int start, int end})> clocks,
  required double heightCm,
}) {
  UnifiedBayesianEstimator arm({required bool pdr}) => UnifiedBayesianEstimator(
    enableIgg3: true,
    enableIae: true,
    enableImm: false,
    enablePdrFusion: pdr,
    enableIodGating: false,
    iaeWindowSize: 10,
    indoorAccuracyInflation: 5.0,
  );
  final gnss = arm(pdr: false);
  final velocity = arm(pdr: false);
  final inherited = arm(pdr: true);
  final gyro = arm(pdr: true);
  final cadence = UlissCadenceReplay();
  final fallback = legacyComputeStrideLength(
    activityType: 'Walking',
    heightCm: heightCm,
    gender: 'male',
  );
  final output = <_WindowOutput>[];
  var fixIndex = 0, imuIndex = 0, headingAccel = 0, gyroIndex = 0;
  double? inheritedHeading;
  for (final clock in clocks) {
    void admit(_Fix fix) {
      final observation = GnssObs(
        point: fix.point,
        timestamp: _timestamp(fix.time),
        accuracyMeters: fix.accuracy,
      );
      for (final estimator in [gnss, velocity, inherited, gyro]) {
        estimator.updateGnss(observation);
      }
      final state = gnss.estimate!;
      if (state.speedMs > 0.4) {
        inheritedHeading = math.atan2(
          state.velocityEastMs,
          state.velocityNorthMs,
        );
      }
    }

    while (fixIndex < visible.length && visible[fixIndex].time <= clock.start) {
      admit(visible[fixIndex++]);
    }
    expect(visible[fixIndex - 1].time, clock.start);
    expect(
      fixIndex == visible.length || visible[fixIndex].time > clock.end,
      isTrue,
    );
    final anchor = gnss.estimate!.position;
    expect(
      [velocity, inherited, gyro].every((x) => x.estimate!.position == anchor),
      isTrue,
    );
    while (acceleration[headingAccel].$1 < clock.start - _second) {
      headingAccel++;
    }
    while (gyroIndex < angularRate.length &&
        angularRate[gyroIndex].$1 <= clock.start) {
      gyroIndex++;
    }
    final course = inheritedHeading;
    final heading = course == null
        ? null
        : _GyroHeading(course, acceleration, headingAccel, clock.start);
    final paths = {
      for (final key in [
        'gnss_only',
        'hold',
        'constant_velocity',
        'aetron_pdr_imu',
        'pdr_gyro_heading',
      ])
        key: <_Local?>[],
    };
    final scalar = <double?>[];
    var contiguous = true;
    var zeros = 0;
    for (var t = clock.start + _second; t <= clock.end; t += _second) {
      final stamp = _timestamp(t);
      final before = imuIndex;
      while (imuIndex < acceleration.length && acceleration[imuIndex].$1 <= t) {
        cadence.add(acceleration[imuIndex++]);
      }
      final available =
          imuIndex > before && acceleration[imuIndex - 1].$1 > t - _second;
      contiguous = contiguous && available;
      final spm = cadence.cadenceSpm;
      final length =
          LegacyResearchWalkingStepLength.estimateMeters(
            activityType: 'Walking',
            heightCm: heightCm,
            cadenceSpm: spm,
          ) ??
          fallback;
      scalar.add(available ? length * (spm / 60.0) : null);
      if (available && spm == 0) zeros++;
      velocity.predict(stamp);
      final pdrAvailable = contiguous && course != null;
      if (pdrAvailable) {
        inherited.updatePdr(
          PdrObs(
            timestamp: stamp,
            stepLengthMeters: length,
            cadenceSpm: spm.toDouble(),
            headingRad: course,
          ),
        );
      }
      while (gyroIndex < angularRate.length && angularRate[gyroIndex].$1 <= t) {
        heading?.add(angularRate[gyroIndex]);
        gyroIndex++;
      }
      if (pdrAvailable && heading != null) {
        gyro.updatePdr(
          PdrObs(
            timestamp: stamp,
            stepLengthMeters: length,
            cadenceSpm: spm.toDouble(),
            headingRad: heading.radians,
          ),
        );
      }
      paths['gnss_only']!.add(null);
      paths['hold']!.add((east: 0, north: 0));
      for (final (key, estimator) in [
        ('constant_velocity', velocity),
        ('aetron_pdr_imu', inherited),
        ('pdr_gyro_heading', gyro),
      ]) {
        final value = estimator.estimate!;
        paths[key]!.add(
          value.timestamp == stamp ? _localDelta(value.position, anchor) : null,
        );
      }
    }
    int? recovery;
    bool? equal;
    if (fixIndex < visible.length) {
      final next = visible[fixIndex++];
      recovery = next.time - clock.end;
      expect(recovery, isPositive);
      admit(next);
      final reference = gnss.estimate!;
      equal = [velocity, inherited, gyro].every((x) {
        final out = x.estimate!;
        return out.position == reference.position &&
            out.velocityEastMs == reference.velocityEastMs &&
            out.velocityNorthMs == reference.velocityNorthMs &&
            out.nis == reference.nis;
      });
    }
    output.add((
      positions: paths,
      stepMeters: scalar,
      recoveryDelay: recovery,
      sameRecoveryState: equal,
      zeroCadenceBins: zeros,
    ));
  }
  return output;
}

Map<String, Object?> _scorePositions(
  List<_Local?> estimate,
  List<_Local> truth,
  Set<int> matched,
) {
  var n = 0, common = 0;
  var squared = 0.0, commonSquared = 0.0;
  for (var i = 0; i < truth.length; i++) {
    final point = estimate[i];
    if (point == null) continue;
    final error = _distance(point, truth[i]);
    n++;
    squared += error * error;
    if (matched.contains(i)) {
      common++;
      commonSquared += error * error;
    }
  }
  return {
    'position_n': n,
    'sse_m2': n > 0 ? squared : null,
    'common_position_n': common,
    'common_sse_m2': common > 0 ? commonSquared : null,
    'endpoint_error_m': estimate.last == null
        ? null
        : _distance(estimate.last!, truth.last),
    'signed_distance_error_m': n == truth.length
        ? _pathLength(estimate.cast<_Local>()) - _pathLength(truth)
        : null,
  };
}
