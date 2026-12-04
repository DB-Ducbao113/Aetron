import 'package:fitness_exercise_application/features/workout/domain/services/estimation/state_estimator.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/estimation/unified_bayesian_estimator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final origin = DateTime.utc(2026);
  DateTime t(int sec) => origin.add(Duration(seconds: sec));

  test('experimental PDR egress never feeds the internal GNSS filter', () {
    final gnssOnly = UnifiedBayesianEstimator(enablePdrFusion: false);
    final pdr = UnifiedBayesianEstimator();
    GnssObs fix(int sec, double lat) =>
        GnssObs(point: LatLng(lat, 106), timestamp: t(sec), accuracyMeters: 5);
    for (final f in [fix(0, 10), fix(1, 10.00002)]) {
      gnssOnly.updateGnss(f);
      pdr.updateGnss(f);
    }
    final pdrStep = PdrObs(
      timestamp: t(2),
      stepLengthMeters: .75,
      cadenceSpm: 120,
      headingRad: 0,
    );
    final before = pdr.estimate!;
    pdr.updatePdr(pdrStep);
    final propagated = pdr.estimate!;
    expect(propagated.timestamp, t(2));
    expect(propagated.position, isNot(before.position));
    expect(propagated.nis, before.nis);
    pdr.updatePdr(pdrStep);
    expect(pdr.estimate, same(propagated));

    final recovered = fix(3, 10.00021);
    gnssOnly.updateGnss(recovered);
    pdr.updateGnss(recovered);
    expect(pdr.estimate!.position, gnssOnly.estimate!.position);
    expect(pdr.estimate!.nis, gnssOnly.estimate!.nis);
    expect(pdr.estimate!.velocityNorthMs, gnssOnly.estimate!.velocityNorthMs);
    expect(pdr.estimate!.velocityEastMs, gnssOnly.estimate!.velocityEastMs);
    pdr.reset();
    pdr.updatePdr(pdrStep);
    expect(pdr.estimate, isNull);
  });
}
