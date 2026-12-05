import 'package:flutter_test/flutter_test.dart';
import '../tooling/verification/adaptive_tracking/calibrate_selected_walking.dart'
    as study;
import '../tooling/verification/adaptive_tracking/calibrate_gps.dart'
    as existing;

void main() {
  test('a distance improvement cannot conceal worse reference position', () {
    final baseline = <String, dynamic>{
      'source': {'distance_absolute_error_m': 10.0, 'position_rmse_m': 2.0},
    };
    expect(
      study.noRegression({
        'source': {'distance_absolute_error_m': 5.0, 'position_rmse_m': 3.0},
      }, baseline),
      isFalse,
    );
    expect(
      study.noRegression({
        'source': {'distance_absolute_error_m': 5.0, 'position_rmse_m': 2.0},
      }, baseline),
      isTrue,
    );
  });
  test('missing candidate support fails instead of dropping an endpoint', () {
    final baseline = <String, dynamic>{
      'source': {'stationary_false_m': 1.0},
    };
    expect(study.noRegression({}, baseline), isFalse);
    expect(
      study.noRegression({
        'source': {'stationary_false_m': null},
      }, baseline),
      isFalse,
    );
  });
  test('unequal device-view counts do not overweight a physical group', () {
    final result = existing.aggregate([
      for (var i = 0; i < 10; i++)
        {'dataset': 'source', 'group': 'a', 'distance_absolute_error_m': 10.0},
      {'dataset': 'source', 'group': 'b', 'distance_absolute_error_m': 30.0},
    ]);
    expect(result['source']['distance_absolute_error_m'], 20.0);
  });
}
