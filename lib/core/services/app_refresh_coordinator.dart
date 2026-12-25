import 'dart:async';

import 'refresh_data_view.dart';
import 'refresh_owner_domain_lane.dart';

enum CycleOutcome { pending, complete, partial, unavailable, invalidated }
enum FetchOutcome { pending, success, empty, invalidated, error, unavailable }
enum SafeErrorCode { offline, timeout, remoteFailure, storageFailure, unknown }
enum PublishOutcome { none, eligibleCache, remote, mutation }
enum InvalidationReason { signedOut, viewChanged, featureOwnerMismatch, entityOwnerMismatch, superseded, deleted, secondViewChange }

final class DomainResult {
  const DomainResult({required this.fetch, required this.publication, required this.persistence, this.invalidation, this.safeErrorCode});
  final FetchOutcome fetch;
  final PublishOutcome publication;
  final PersistOutcome persistence;
  final InvalidationReason? invalidation;
  final SafeErrorCode? safeErrorCode;
}

final class RefreshResult {
  const RefreshResult(this.key, this.view, this.outcome, this.domains);
  final CycleKey? key;
  final DataView? view;
  final CycleOutcome outcome;
  final Map<RefreshDomain, DomainResult> domains;
}

abstract interface class AppRefreshCoordinator {
  Future<RefreshResult> refresh(String featureOwner);
  RefreshResult get state;
  void afterMutation(OperationStamp op);
}

typedef DomainRefresh = Future<DomainResult> Function(OperationStamp stamp);

final class _RefreshCycle {
  _RefreshCycle(this.key, this.view, this.generations);
  final CycleKey key;
  DataView view;
  final Map<RefreshDomain, int> generations;
  final completer = Completer<RefreshResult>();
  final Map<RefreshDomain, DomainResult> results = {};
  bool rebound = false;
  bool followUp = false;
  int round = 0;
  Completer<void>? viewChanged;
  int? observedRenewal;
  bool secondRenewal = false;
}

final class CoordinatedAppRefresh implements AppRefreshCoordinator {
  CoordinatedAppRefresh(this.sampler, this.lane, this.handlers, {this.onState});
  final DataViewSampler sampler;
  final OwnerDomainLane lane;
  final Map<RefreshDomain, DomainRefresh> handlers;
  final void Function(RefreshResult)? onState;
  _RefreshCycle? _active;
  int _nextCycle = 0;
  RefreshResult _state = const RefreshResult(null, null, CycleOutcome.unavailable, {});

  @override
  RefreshResult get state => _state;

  void _publish(_RefreshCycle cycle, CycleOutcome outcome) {
    if (!identical(_active, cycle) ||
        !sampler.accepts(cycle.view, cycle.key.ownerId)) {
      return;
    }
    _state = RefreshResult(cycle.key, cycle.view, outcome, Map.unmodifiable(cycle.results));
    onState?.call(_state);
  }

  bool _sameGenerations(_RefreshCycle cycle) => handlers.keys.every(
      (domain) => lane.mutationGeneration(cycle.key.ownerId, domain) == cycle.generations[domain]);

  @override
  Future<RefreshResult> refresh(String featureOwner) {
    final view = sampler.sample(featureOwner);
    if (view == null) {
      // A delayed caller for another owner must not invalidate the live cycle.
      // Sampling the active owner still observes sign-out and owner transitions.
      final active = _active;
      if (active != null) {
        final activeView = sampler.sample(active.key.ownerId);
        if (activeView != null &&
            activeView.ownerSegment == active.key.ownerSegment) {
          return Future.value(
            const RefreshResult(null, null, CycleOutcome.unavailable, {}),
          );
        }
      }
      _active = null;
      _state = const RefreshResult(null, null, CycleOutcome.unavailable, {});
      onState?.call(_state);
      return Future.value(_state);
    }
    final old = _active;
    if (old != null && old.key.ownerId == view.ownerId &&
        old.key.ownerSegment == view.ownerSegment && _sameGenerations(old)) {
      if (view.revision != old.view.revision) {
        if (old.rebound || (old.observedRenewal != null &&
            old.observedRenewal != view.revision)) {
          old.secondRenewal = true;
        } else {
          old.observedRenewal = view.revision;
        }
        final signal = old.viewChanged;
        if (signal != null && !signal.isCompleted) signal.complete();
      }
      return old.completer.future;
    }
    final key = CycleKey(view.ownerId, view.ownerSegment, ++_nextCycle);
    final cycle = _RefreshCycle(key, view, {for (final domain in handlers.keys) domain: lane.mutationGeneration(view.ownerId, domain)});
    _active = cycle;
    for (final domain in handlers.keys) {
      cycle.results[domain] = const DomainResult(fetch: FetchOutcome.pending, publication: PublishOutcome.none, persistence: PersistOutcome.pending);
    }
    _publish(cycle, CycleOutcome.pending);
    unawaited(_run(cycle));
    return cycle.completer.future;
  }

  Future<void> _run(_RefreshCycle cycle) async {
    List<DomainResult> results = const [];
    while (true) {
      final round = ++cycle.round;
      final view = cycle.view;
      final viewChanged = Completer<void>();
      cycle.viewChanged = viewChanged;
      final pending = Future.wait(handlers.entries.map((entry) =>
          _runDomain(cycle, entry.key, entry.value, view, round, viewChanged)));
      final completed = await Future.any<List<DomainResult>?>([
        pending,
        viewChanged.future.then((_) => null),
      ]);
      final live = sampler.sample(cycle.key.ownerId);
      if (identical(_active, cycle) && live != null &&
          live.ownerSegment == cycle.key.ownerSegment &&
          live.revision != view.revision && !cycle.rebound &&
          !cycle.secondRenewal && _sameGenerations(cycle)) {
        cycle.rebound = true;
        cycle.view = live;
        for (final domain in handlers.keys) {
          cycle.results[domain] = const DomainResult(
            fetch: FetchOutcome.pending,
            publication: PublishOutcome.none,
            persistence: PersistOutcome.pending,
          );
        }
        _publish(cycle, CycleOutcome.pending);
        continue;
      }
      results = completed ?? const [];
      break;
    }
    final current = identical(_active, cycle) && sampler.accepts(cycle.view, cycle.key.ownerId) && _sameGenerations(cycle);
    final CycleOutcome outcome;
    if (!current) {
      outcome = CycleOutcome.invalidated;
    } else if (results.every((result) => result.fetch == FetchOutcome.success || result.fetch == FetchOutcome.empty)) {
      outcome = results.any((result) => result.persistence == PersistOutcome.failed || result.persistence == PersistOutcome.unknown || result.persistence == PersistOutcome.quarantined || result.persistence == PersistOutcome.pending) ? CycleOutcome.partial : CycleOutcome.complete;
    } else if (results.any((result) => result.publication != PublishOutcome.none || result.fetch == FetchOutcome.success || result.fetch == FetchOutcome.empty)) {
      outcome = CycleOutcome.partial;
    } else {
      outcome = CycleOutcome.unavailable;
    }
    final result = RefreshResult(cycle.key, cycle.view, outcome, Map.unmodifiable(cycle.results));
    final stillActive = identical(_active, cycle);
    if (stillActive) {
      final live = sampler.sample(cycle.key.ownerId);
      if (live == null || live.ownerSegment != cycle.key.ownerSegment) {
        _state = const RefreshResult(null, null, CycleOutcome.unavailable, {});
        onState?.call(_state);
      } else {
        _publish(cycle, outcome);
      }
      _active = null;
    }
    cycle.completer.complete(result);
    if (cycle.followUp && stillActive && sampler.accepts(cycle.view, cycle.key.ownerId)) {
      scheduleMicrotask(() => refresh(cycle.key.ownerId));
    }
  }

  Future<DomainResult> _runDomain(_RefreshCycle cycle, RefreshDomain domain, DomainRefresh handler, DataView view, int round, Completer<void> viewChanged) async {
      final stamp = lane.beginRead(view, domain, cycle: cycle.key);
      DomainResult result;
      try {
        result = await handler(stamp);
      } catch (_) {
        result = const DomainResult(fetch: FetchOutcome.error, publication: PublishOutcome.none, persistence: PersistOutcome.notApplicable, safeErrorCode: SafeErrorCode.remoteFailure);
      }
      if (!identical(_active, cycle) || cycle.round != round) {
        return const DomainResult(fetch: FetchOutcome.invalidated, publication: PublishOutcome.none, persistence: PersistOutcome.quarantined, invalidation: InvalidationReason.superseded);
      }
      final live = sampler.sample(cycle.key.ownerId);
      if (live == null || live.ownerSegment != cycle.key.ownerSegment) {
        if (!viewChanged.isCompleted) viewChanged.complete();
        return const DomainResult(fetch: FetchOutcome.invalidated, publication: PublishOutcome.none, persistence: PersistOutcome.quarantined, invalidation: InvalidationReason.viewChanged);
      }
      if (live.revision != view.revision) {
        if (!viewChanged.isCompleted) viewChanged.complete();
        return DomainResult(fetch: FetchOutcome.invalidated, publication: PublishOutcome.none, persistence: PersistOutcome.quarantined, invalidation: cycle.rebound ? InvalidationReason.secondViewChange : InvalidationReason.viewChanged);
      } else if (!lane.accepts(stamp, cycle.key.ownerId)) {
        result = const DomainResult(fetch: FetchOutcome.invalidated, publication: PublishOutcome.none, persistence: PersistOutcome.quarantined, invalidation: InvalidationReason.superseded);
      }
      cycle.results[domain] = result;
      _publish(cycle, CycleOutcome.pending);
      return result;
  }

  @override
  void afterMutation(OperationStamp op) {
    final cycle = _active;
    if (cycle != null && cycle.key.ownerId == op.view.ownerId && cycle.key.ownerSegment == op.view.ownerSegment) {
      cycle.followUp = true;
    } else if (sampler.accepts(op.view, op.view.ownerId)) {
      scheduleMicrotask(() => refresh(op.view.ownerId));
    }
  }
}
