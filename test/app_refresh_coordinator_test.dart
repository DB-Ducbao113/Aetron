import 'dart:async';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String owner) => Session(accessToken: 'synthetic', tokenType: 'bearer', user: User(id: owner, appMetadata: const {}, userMetadata: const {}, aud: 'test', createdAt: '2026-01-01T00:00:00Z'));
const _success = DomainResult(fetch: FetchOutcome.success, publication: PublishOutcome.remote, persistence: PersistOutcome.notApplicable);

void main() {
  test('two observed renewals exhaust the same-cycle rebind', () async {
    Session? session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final pending = Completer<DomainResult>();
    var calls = 0;
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.goal: (_) {
        calls++;
        return pending.future;
      },
    });
    final cycle = coordinator.refresh('a');
    session = _session('a');
    expect(identical(coordinator.refresh('a'), cycle), isTrue);
    session = _session('a');
    expect(identical(coordinator.refresh('a'), cycle), isTrue);
    expect((await cycle.timeout(const Duration(seconds: 1))).outcome,
        CycleOutcome.invalidated);
    expect(calls, 1);
    pending.complete(_success);
  });

  test('renewal pull rebinds without waiting for old held reads', () async {
    Session? session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final calls = <Completer<DomainResult>>[];
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.goal: (_) {
        final result = Completer<DomainResult>();
        calls.add(result);
        return result.future;
      },
    });
    final cycle = coordinator.refresh('a');
    session = _session('a');
    expect(identical(cycle, coordinator.refresh('a')), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(2));
    calls.last.complete(_success);
    expect((await cycle).outcome, CycleOutcome.complete);
    calls.first.complete(_success);
    await Future<void>.delayed(Duration.zero);
    expect(coordinator.state.outcome, CycleOutcome.complete);
  });

  test('same-owner renewal rebinds previously completed domains', () async {
    Session? session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final profile = <Completer<DomainResult>>[];
    final goals = <Completer<DomainResult>>[];
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.profile: (_) {
        final result = Completer<DomainResult>();
        profile.add(result);
        return result.future;
      },
      RefreshDomain.goal: (_) {
        final result = Completer<DomainResult>();
        goals.add(result);
        return result.future;
      },
    });
    final cycle = coordinator.refresh('a');
    profile.first.complete(_success);
    await Future<void>.delayed(Duration.zero);
    session = _session('a');
    goals.first.complete(_success);
    await Future<void>.delayed(Duration.zero);
    expect(profile, hasLength(2));
    expect(goals, hasLength(2));
    profile.last.complete(_success);
    goals.last.complete(_success);
    expect((await cycle).outcome, CycleOutcome.complete);
  });

  test('an observed owner change cannot publish the old cycle status', () async {
    Session? session = _session('a');
    String? owner = 'a';
    final sampler = LiveDataViewSampler(() => session, () => owner);
    final lane = SharedOwnerDomainLane(sampler);
    final pending = Completer<DomainResult>();
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.goal: (_) => pending.future,
    });
    final old = coordinator.refresh('a');
    session = _session('b');
    owner = 'b';
    pending.complete(_success);
    expect((await old).outcome, CycleOutcome.invalidated);
    expect(coordinator.state.key, isNull);
    expect(coordinator.state.outcome, CycleOutcome.unavailable);
  });

  test('a stale feature owner cannot clear the current owner cycle', () async {
    final session = _session('b');
    final sampler = LiveDataViewSampler(() => session, () => 'b');
    final lane = SharedOwnerDomainLane(sampler);
    final pending = Completer<DomainResult>();
    final coordinator = CoordinatedAppRefresh(sampler, lane, {
      RefreshDomain.goal: (_) => pending.future,
    });
    final current = coordinator.refresh('b');
    final key = coordinator.state.key;
    final stale = await coordinator.refresh('a');
    expect(stale.outcome, CycleOutcome.unavailable);
    expect(coordinator.state.key, same(key));
    expect(coordinator.state.outcome, CycleOutcome.pending);
    pending.complete(_success);
    expect((await current).outcome, CycleOutcome.complete);
  });

  test('coalesces same view; A B A is independent from held A1', () async {
    Session? current = _session('a'); String? owner = 'a';
    final sampler = LiveDataViewSampler(() => current, () => owner);
    final lane = SharedOwnerDomainLane(sampler);
    final calls = <Completer<DomainResult>>[];
    final coordinator = CoordinatedAppRefresh(sampler, lane, {RefreshDomain.goal: (_) { final c = Completer<DomainResult>(); calls.add(c); return c.future; }});
    final a1 = coordinator.refresh('a');
    final joined = coordinator.refresh('a');
    expect(identical(a1, joined), isTrue);
    expect(calls.length, 1);
    current = _session('b'); owner = 'b';
    final b = coordinator.refresh('b');
    expect(calls.length, 2);
    current = _session('a'); owner = 'a';
    final a2 = coordinator.refresh('a');
    expect(calls.length, 3);
    calls[0].complete(_success);
    expect((await a1).outcome, CycleOutcome.invalidated);
    expect(coordinator.state.key?.ownerSegment, sampler.sample('a')!.ownerSegment);
    calls[1].complete(_success); calls[2].complete(_success);
    await b;
    expect((await a2).outcome, CycleOutcome.complete);
  });

  test('one rebind for changed view, stale result never publishes', () async {
    Session? current = _session('a');
    final sampler = LiveDataViewSampler(() => current, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final calls = <Completer<DomainResult>>[];
    final coordinator = CoordinatedAppRefresh(sampler, lane, {RefreshDomain.goal: (_) { final c = Completer<DomainResult>(); calls.add(c); return c.future; }});
    final future = coordinator.refresh('a');
    current = _session('a');
    calls[0].complete(_success);
    await Future<void>.delayed(Duration.zero);
    expect(calls.length, 2);
    calls[1].complete(_success);
    expect((await future).outcome, CycleOutcome.complete);
  });
  test('mutation during a cycle schedules a distinct follow-up', () async {
    final session = _session('a');
    final sampler = LiveDataViewSampler(() => session, () => 'a');
    final lane = SharedOwnerDomainLane(sampler);
    final calls = <Completer<DomainResult>>[];
    final coordinator = CoordinatedAppRefresh(sampler, lane, {RefreshDomain.goal: (_) { final c = Completer<DomainResult>(); calls.add(c); return c.future; }});
    final first = coordinator.refresh('a');
    final mutation = lane.beginMutation(sampler.sample('a')!, RefreshDomain.goal);
    coordinator.afterMutation(mutation);
    calls.first.complete(_success);
    expect((await first).outcome, CycleOutcome.invalidated);
    await Future<void>.delayed(Duration.zero);
    expect(calls.length, 2);
    calls.last.complete(_success);
    await Future<void>.delayed(Duration.zero);
    expect(coordinator.state.outcome, CycleOutcome.complete);
  });

}
