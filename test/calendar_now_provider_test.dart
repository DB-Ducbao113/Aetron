import 'package:fitness_exercise_application/core/providers/current_date_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'calendarNowProvider default returns DateTime.now tear-off and evaluates per call',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final firstCallable = container.read(calendarNowProvider);
      expect(identical(firstCallable, DateTime.now), isTrue);

      final t1 = firstCallable();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final secondCallable = container.read(calendarNowProvider);
      expect(identical(secondCallable, DateTime.now), isTrue);
      final t2 = secondCallable();

      expect(t2.isAfter(t1), isTrue);
    },
  );

  test(
    'calendarNowProvider override is observed reactively via ref.watch without caching',
    () {
      var calls = 0;
      var current = DateTime(2026, 12, 1, 9);
      final observerProvider = Provider<DateTime>((ref) {
        return ref.watch(calendarNowProvider)();
      });

      final container = ProviderContainer(
        overrides: [
          calendarNowProvider.overrideWithValue(() {
            calls++;
            return current;
          }),
        ],
      );
      addTearDown(container.dispose);

      expect(container.read(observerProvider), DateTime(2026, 12, 1, 9));
      expect(calls, 1);

      // Same override value re-uses provider state (no new polling timer).
      expect(container.read(observerProvider), DateTime(2026, 12, 1, 9));
      expect(calls, 1);

      // Updating the override invalidates ref.watch dependents immediately.
      current = DateTime(2026, 12, 2, 9);
      container.updateOverrides([
        calendarNowProvider.overrideWithValue(() {
          calls++;
          return current;
        }),
      ]);
      expect(container.read(observerProvider), DateTime(2026, 12, 2, 9));
      expect(calls, 2);
    },
  );
}
