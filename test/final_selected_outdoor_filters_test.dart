import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/selected_outdoor_filters.dart';

void main() {
  test('Caramaschi Eq8 independent hand calculation', () {
    final axis = CaramaschiAxis(0, 2);
    // P-= [44,16;16,8], R=4: K=[11/12,1/3].
    expect(axis.update(12, 2, 1), closeTo(11, 1e-12));
    expect(axis.velocity, closeTo(4, 1e-12));
    expect(() => axis.update(12, 0, 1), throwsArgumentError);
  });
  test('running uses measured speed once and breaks missing-speed spans', () {
    final filter = AdaptiveIirRunningSpeed();
    expect(filter.update(3, 1), isNull);
    expect(filter.update(3, 1), closeTo(3, 1e-12));
    for (var i = 0; i < 10; i++) {
      expect(filter.update(3, 1), closeTo(3, 1e-10));
    }
    expect(filter.update(-1, 1), isNull);
    expect(filter.update(0, 1), isNull);
    expect(filter.update(0, 1), 0);
    expect(filter.update(6, 1), 6);
    filter.reset();
    expect(filter.speed, isNull);
  });
}
