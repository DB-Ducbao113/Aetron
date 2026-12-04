import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_motion_accounting.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Range = (int beginUs, int endUs);

void main() {
  test(
    'M3-01 paused delayed duplicated motion uses the union of owned intervals',
    () {
      const active = <_Range>[(0, 1500000), (2500000, 5000000)];
      const offeredOutOfOrder = <_Range>[
        (3200000, 4100000),
        (1100000, 3300000),
        (1100000, 3300000),
        (500000, 1200000),
      ];
      const stationary = <_Range>[(4100000, 4600000)];
      // Enumerate elementary intervals using the independent set-membership
      // oracle. Classify only intervals whose active/source membership is known.
      final edges = {
        for (final (start, end) in [
          ...active,
          ...offeredOutOfOrder,
          ...stationary,
        ]) ...[start, end],
      }.toList()..sort();
      int movingUs = 0;
      int stationaryUs = 0;
      int unknownUs = 0;
      bool covers(List<_Range> ranges, int start, int end) =>
          ranges.any((r) => r.$1 <= start && r.$2 >= end);
      for (var i = 1; i < edges.length; i++) {
        final start = edges[i - 1];
        final end = edges[i];
        if (!covers(active, start, end)) continue;
        if (covers(offeredOutOfOrder, start, end)) {
          movingUs += end - start;
        } else if (covers(stationary, start, end)) {
          stationaryUs += end - start;
        } else {
          unknownUs += end - start;
        }
      }
      final partitionMs = [
        movingUs ~/ 1000,
        stationaryUs ~/ 1000,
        unknownUs ~/ 1000,
      ];
      expect(partitionMs, [2600, 500, 900]);
      expect(partitionMs.reduce((a, b) => a + b), 4000);
      // Individually floored projections are not a conservation check.
      expect(partitionMs.map((part) => part ~/ 1000), [2, 0, 0]);

      final accounting = WorkoutMotionAccounting();
      final epoch = DateTime.utc(2026, 1, 1);
      DateTime at(int micros) => epoch.add(Duration(microseconds: micros));
      accounting.changeLane('step_fallback', at(active.first.$1));
      accounting.changeLane(null, at(active.first.$2));
      accounting.changeLane('step_fallback', at(active.last.$1));
      for (final (start, end) in offeredOutOfOrder) {
        accounting.addOakInterval((
          start: at(start),
          end: at(end),
        ), at(4800000));
      }
      accounting.changeLane(null, at(active.last.$2));
      expect(accounting.movingSeconds, movingUs ~/ 1000000);
      // The baseline public API exposes only the integer projection checked here.
    },
  );

  test(
    'M3-02 the same zero projection can have positive or absent support',
    () {
      final epoch = DateTime.utc(2026, 1, 1);
      final withSupport = WorkoutMotionAccounting();
      withSupport.changeLane('step_fallback', epoch);
      final end = epoch.add(const Duration(milliseconds: 999));
      withSupport.addOakInterval((start: epoch, end: end), end);
      final withoutSupport = WorkoutMotionAccounting();
      withoutSupport.changeLane('step_fallback', epoch);
      expect(withSupport.movingSeconds, 0);
      expect(withoutSupport.movingSeconds, 0);
    },
  );
}
