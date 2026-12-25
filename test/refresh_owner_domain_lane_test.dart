import 'dart:async';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String owner) => Session(accessToken: 'synthetic', tokenType: 'bearer', user: User(id: owner, appMetadata: const {}, userMetadata: const {}, aud: 'test', createdAt: '2026-01-01T00:00:00Z'));

void main() {
  test('late native completion quarantines reads and B progresses', () async {
    Session? current = _session('a'); String? owner = 'a';
    final sampler = LiveDataViewSampler(() => current, () => owner);
    final lane = SharedOwnerDomainLane(sampler);
    final a = sampler.sample('a')!;
    final op = lane.beginRead(a, RefreshDomain.workouts);
    final entered = Completer<void>(); final release = Completer<void>();
    final write = lane.admitWrite(op, () async { entered.complete(); await release.future; return PersistOutcome.committed; });
    await entered.future;
    current = _session('b'); owner = 'b';
    final b = sampler.sample('b')!;
    final bRead = lane.beginRead(b, RefreshDomain.workouts);
    expect(await lane.readEligible(bRead, () async => 91), 91);
    current = _session('a'); owner = 'a';
    final returned = sampler.sample('a')!;
    release.complete();
    expect(await write, PersistOutcome.quarantined);
    final a2 = lane.beginRead(returned, RefreshDomain.workouts);
    var issued = false;
    expect(await lane.readEligible(a2, () async { issued = true; return 80; }), isNull);
    expect(issued, isFalse);
  });

  test('a later mutation invalidates older read without replaying it', () async {
    final session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler); final view = sampler.sample('a')!;
    final old = lane.beginRead(view, RefreshDomain.profile);
    final mutation = lane.beginMutation(view, RefreshDomain.profile);
    expect(lane.accepts(old, 'a'), isFalse);
    var count = 0;
    expect(await lane.admitWrite(mutation, () async { count++; return PersistOutcome.committed; }), PersistOutcome.committed);
    expect(count, 1);
  });

  test('quarantine clears only after a proven current custody barrier', () async {
    final session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final view = sampler.sample('a')!;
    final old = lane.beginRead(view, RefreshDomain.profile);
    expect(await lane.admitWrite(old, () async => PersistOutcome.unknown), PersistOutcome.quarantined);
    final retry = lane.beginRead(view, RefreshDomain.profile);
    expect(await lane.reconcile(retry, () async => false), isFalse);
    expect(lane.isQuarantined('a', RefreshDomain.profile), isTrue);
    final entered = Completer<void>();
    final release = Completer<void>();
    final barrier = lane.reconcile(retry, () async {
      entered.complete();
      await release.future;
      return true;
    });
    await entered.future;
    expect(await lane.readEligible(retry, () async => 80), isNull);
    release.complete();
    expect(await barrier, isTrue);
    expect(await lane.readEligible(retry, () async => 80), 80);
  });

  test('a later mutation invalidates a held reconciliation', () async {
    final session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final view = sampler.sample('a')!;
    final old = lane.beginRead(view, RefreshDomain.profile);
    await lane.admitWrite(old, () async => PersistOutcome.unknown);
    final retry = lane.beginRead(view, RefreshDomain.profile);
    final entered = Completer<void>();
    final release = Completer<void>();
    final barrier = lane.reconcile(retry, () async {
      entered.complete();
      await release.future;
      return true;
    });
    await entered.future;
    final mutation = lane.beginMutation(view, RefreshDomain.profile);
    release.complete();
    expect(await barrier, isFalse);
    expect(lane.isQuarantined('a', RefreshDomain.profile), isTrue);
    expect(await lane.admitWrite(mutation, () async => PersistOutcome.committed), PersistOutcome.committed);
    expect(lane.isQuarantined('a', RefreshDomain.profile), isTrue);
  });
}
