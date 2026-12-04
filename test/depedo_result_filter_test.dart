import 'package:flutter_test/flutter_test.dart';

import 'helpers/benchmark/depedo_result_filter.dart';

void main() {
  const negative = DePedoPrediction.negativeStep;
  const left = DePedoPrediction.leftStep;
  const right = DePedoPrediction.rightStep;

  test('starts unarmed and six negative cycles do not arm it', () {
    final filter = DePedoResultFilter();
    expect(filter.addPrediction(left), isFalse);
    for (var cycle = 0; cycle < 6; cycle++) {
      expect(filter.addPrediction(negative), isFalse);
    }
    expect(filter.addPrediction(right), isFalse);
  });

  test('counts either foot once after seven consecutive negative cycles', () {
    final filter = DePedoResultFilter();
    for (final firstFoot in [left, right]) {
      for (var cycle = 0; cycle < 7; cycle++) {
        expect(filter.addPrediction(negative), isFalse);
      }
      expect(filter.addPrediction(firstFoot), isTrue);
      final otherFoot = firstFoot == left ? right : left;
      expect(filter.addPrediction(otherFoot), isFalse);
      expect(filter.addPrediction(firstFoot), isFalse);
    }
  });

  test('a positive prediction breaks a run of negative cycles', () {
    final filter = DePedoResultFilter();
    for (var run = 0; run < 2; run++) {
      for (var cycle = 0; cycle < 4; cycle++) {
        expect(filter.addPrediction(negative), isFalse);
      }
      expect(filter.addPrediction(left), isFalse);
    }
  });
}
