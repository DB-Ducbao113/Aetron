import 'dart:async';

import 'package:fitness_exercise_application/core/utils/async_serial_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AsyncSerialQueue', () {
    test('executes queued tasks strictly in FIFO order', () async {
      final queue = AsyncSerialQueue();
      final events = <String>[];
      final firstGate = Completer<void>();

      final first = queue.run(() async {
        events.add('start-1');
        await firstGate.future;
        events.add('end-1');
        return 1;
      });
      final second = queue.run(() async {
        events.add('start-2');
        return 2;
      });

      await Future<void>.delayed(Duration.zero);
      expect(events, ['start-1']);

      firstGate.complete();
      expect(await first, 1);
      expect(await second, 2);
      expect(events, ['start-1', 'end-1', 'start-2']);
    });

    test('does not block subsequent operations after an error', () async {
      final queue = AsyncSerialQueue();
      final failed = queue.run<int>(() async {
        throw StateError('boom');
      });
      final recovered = queue.run<int>(() async => 42);

      await expectLater(failed, throwsStateError);
      expect(await recovered, 42);
    });
  });

  group('KeyedAsyncSerialQueue', () {
    test(
      'serializes per key while allowing independent keys to overlap',
      () async {
        final queue = KeyedAsyncSerialQueue<String>();
        final events = <String>[];
        final userAGate = Completer<void>();

        final a1 = queue.run('user-a', () async {
          events.add('a1-start');
          await userAGate.future;
          events.add('a1-end');
        });
        final a2 = queue.run('user-a', () async {
          events.add('a2');
        });
        final b1 = queue.run('user-b', () async {
          events.add('b1');
        });

        await b1;
        expect(events, containsAllInOrder(['a1-start', 'b1']));
        expect(events, isNot(contains('a2')));

        userAGate.complete();
        await Future.wait([a1, a2]);
        expect(events, ['a1-start', 'b1', 'a1-end', 'a2']);
      },
    );
  });
}
