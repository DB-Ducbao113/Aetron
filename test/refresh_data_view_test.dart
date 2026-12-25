import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String owner) => Session(
  accessToken: 'synthetic', tokenType: 'bearer',
  user: User(id: owner, appMetadata: const {}, userMetadata: const {}, aud: 'test', createdAt: '2026-01-01T00:00:00Z'),
);

void main() {
  test('live reference renewal and observed A B A never revive old view', () {
    final first = _session('a');
    Session? current = first;
    String? owner = 'a';
    final sampler = LiveDataViewSampler(() => current, () => owner);
    final a1 = sampler.sample('a')!;
    expect(sampler.accepts(a1, 'a', entityOwner: 'a'), isTrue);
    current = _session('a');
    final renewed = sampler.sample('a')!;
    expect(renewed.ownerSegment, a1.ownerSegment);
    expect(renewed.revision, greaterThan(a1.revision));
    expect(sampler.accepts(a1, 'a'), isFalse);
    current = _session('b'); owner = 'b';
    final b = sampler.sample('b')!;
    expect(b.ownerSegment, greaterThan(renewed.ownerSegment));
    current = first; owner = 'a';
    final a2 = sampler.sample('a')!;
    expect(a2.ownerSegment, greaterThan(b.ownerSegment));
    expect(sampler.accepts(a1, 'a'), isFalse);
    expect(sampler.accepts(a2, 'a', entityOwner: 'b'), isFalse);
  });

  test('stale events only cause resample and signed out is not a guest', () {
    Session? current = _session('a');
    String? owner = 'a';
    final sampler = LiveDataViewSampler(() => current, () => owner);
    final a = sampler.sample('a')!;
    current = _session('b'); owner = 'b';
    sampler.onSdkEvent();
    expect(sampler.accepts(a, 'a'), isFalse);
    expect(sampler.sample('a'), isNull);
    expect(sampler.sample('b'), isNotNull);
    current = null; owner = null;
    expect(sampler.sample('b'), isNull);
    expect(sampler.sample('local_user'), isNull);
  });
}
