import 'dart:async';

/// Serializes asynchronous operations in FIFO order without letting an earlier
/// failure poison subsequent queued tasks. Callers still receive their own
/// returned future or error.
final class AsyncSerialQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() operation) {
    final next = _tail.then((_) => operation());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }
}

/// Keyed collection of [AsyncSerialQueue] instances that evicts idle keys once
/// their tail settles.
final class KeyedAsyncSerialQueue<K extends Object> {
  final Map<K, Future<void>> _tails = {};

  Future<T> run<T>(K key, Future<T> Function() operation) {
    final result = (_tails[key] ?? Future<void>.value()).then(
      (_) => operation(),
    );
    final tail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _tails[key] = tail;
    unawaited(
      tail.then((_) {
        if (identical(_tails[key], tail)) {
          _tails.remove(key);
        }
      }),
    );
    return result;
  }
}
