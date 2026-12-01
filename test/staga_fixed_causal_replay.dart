part of 'staga_published_stop_benchmark_test.dart';

void _registerFixedCausalReplay(String path) {
  const inputDigest =
      '7a712216959121a31c3cbd144e5b389a2303be34f97491bada3f12eaaf9105df';
  const assessmentStart = 20000;
  const assessmentEnd = 40000;

  test('Fixed exposed STAGA causal comparison', () {
    final bytes = File(path).readAsBytesSync();
    expect(sha256.convert(bytes).toString(), inputDigest);

    final rows = <StagaRow>[];
    final lines = const LineSplitter().convert(utf8.decode(bytes));
    for (var i = 1; i < lines.length && rows.length < assessmentEnd; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final fields = line.split(',');
      if (fields.length < 7) continue;
      final label = fields[6].trim().toLowerCase();
      if (label != 'stop' && label != 'trip') continue;
      final ts = DateTime.parse(fields[0].trim()).toUtc();
      if (rows.isNotEmpty && ts.isBefore(rows.last.ts)) {
        fail('STAGA timestamps must be chronological at row ${rows.length}');
      }
      rows.add((
        ts: ts,
        pt: LatLng(double.parse(fields[4]), double.parse(fields[3])),
        isStopGt: label == 'stop',
      ));
    }
    expect(rows, hasLength(assessmentEnd));

    final assessment = rows.sublist(assessmentStart, assessmentEnd);
    final predictions = {
      'legacy_speed_gate_0_5ms': _runLegacySpeedGate(assessment),
      'zheng_2009_causal_published_radius': _runDetector(
        ZhengStayPointDetector(
          thetaDMeters: 200,
          thetaT: const Duration(minutes: 20),
        ),
        assessment,
      ),
      'zheng_2009_causal_historical': _runDetector(
        ZhengStayPointDetector(
          thetaDMeters: 100,
          thetaT: const Duration(seconds: 120),
        ),
        assessment,
      ),
      'imm_1988_causal_historical': _runDetector(
        ImmStopDetector(
          pStayStationary: 0.99,
          pStayMoving: 0.99,
          qMovingAccelStd: 0.5,
        ),
        assessment,
      ),
    };
    final truthStops = assessment.where((row) => row.isStopGt).length;
    final scores = predictions.map((name, predicted) {
      final result = _score(assessment, predicted);
      final predictedStops = predicted.where((stopped) => stopped).length;
      final falseStops = result['false_stop_samples']!.toInt();
      final trueStops = predictedStops - falseStops;
      return MapEntry(name, {
        ...result,
        'tp': trueStops,
        'fp': falseStops,
        'fn': truthStops - trueStops,
        'tn': assessment.length - truthStops - falseStops,
        if (name != 'zheng_2009_causal_published_radius')
          'transition_timing': _transitionTiming(assessment, predicted),
      });
    });

    stdout.writeln(
      jsonEncode({
        'input_sha256': inputDigest,
        'source_role': 'exposed assessment only',
        'assessment_start_admitted_ordinal': assessmentStart,
        'assessment_end_admitted_ordinal_exclusive': assessmentEnd,
        'assessment_first_utc': assessment.first.ts.toIso8601String(),
        'assessment_last_utc': assessment.last.ts.toIso8601String(),
        'scores': scores,
      }),
    );
  }, tags: ['external-data']);
}
