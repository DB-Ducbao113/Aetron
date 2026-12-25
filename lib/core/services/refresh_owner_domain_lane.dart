import 'refresh_data_view.dart';

enum RefreshDomain { workouts, profile, goal, recovery }
enum PersistOutcome { notApplicable, pending, committed, failed, unknown, quarantined }

final class CycleKey {
  const CycleKey(this.ownerId, this.ownerSegment, this.cycleId);
  final String ownerId;
  final int ownerSegment;
  final int cycleId;
}

final class OperationStamp {
  const OperationStamp(
    this.view,
    this.cycle,
    this.domain,
    this.request,
    this.mutation, {
    this.isMutation = false,
    this.isOwnerDelete = false,
    this.ownerDeleteGeneration = 0,
  });
  final DataView view;
  final CycleKey? cycle;
  final RefreshDomain domain;
  final int request;
  final int mutation;
  final bool isMutation;
  final bool isOwnerDelete;
  final int ownerDeleteGeneration;
}

abstract interface class OwnerDomainLane {
  OperationStamp beginRead(DataView view, RefreshDomain domain, {CycleKey? cycle});
  OperationStamp beginMutation(DataView view, RefreshDomain domain);
  bool accepts(OperationStamp op, String featureOwner, {String? entityOwner});
  Future<T?> readEligible<T>(OperationStamp op, Future<T?> Function() read);
  Future<PersistOutcome> admitWrite(OperationStamp op, Future<PersistOutcome> Function() issue);
  /// The callback must observe a completed physical barrier and independently
  /// establish custody without replacing later mutations or tombstones.
  Future<bool> reconcile(OperationStamp op, Future<bool> Function() establishCustody);
  void finishMutation(OperationStamp op, PersistOutcome outcome);
  int mutationGeneration(String owner, RefreshDomain domain);
}

final class _LaneState {
  int request = 0;
  int mutation = 0;
  int nativeInFlight = 0;
  bool quarantined = false;
  int quarantineRevision = 0;
  Future<void> tail = Future<void>.value();
}

/// Scoped handle for a single owner-wide deletion attempt on a lane.
final class OwnerDeleteToken {
  const OwnerDeleteToken._({
    required this.ownerId,
    required this.attemptId,
    required this.previousGeneration,
    required this.bumpedGeneration,
  });

  final String ownerId;
  final int attemptId;
  final int previousGeneration;
  final bool bumpedGeneration;
}

final class _OwnerDeleteFence {
  final Set<int> activeAttempts = {};
  bool quarantined = false;
  int generation = 0;

  bool get isActive => activeAttempts.isNotEmpty;
}

final class SharedOwnerDomainLane implements OwnerDomainLane {
  SharedOwnerDomainLane(this.sampler);
  final DataViewSampler sampler;
  final Map<(String, RefreshDomain), _LaneState> _states = {};
  final Map<String, _OwnerDeleteFence> _ownerFences = {};
  int _nextDeleteAttemptId = 0;

  _LaneState _state(String owner, RefreshDomain domain) =>
      _states.putIfAbsent((owner, domain), _LaneState.new);

  int _ownerDeleteGeneration(String owner) =>
      _ownerFences[owner]?.generation ?? 0;

  bool _isOwnerDeleteBlocked(String owner, int capturedGeneration) {
    final fence = _ownerFences[owner];
    if (fence == null) return false;
    return fence.isActive ||
        fence.quarantined ||
        capturedGeneration != fence.generation;
  }

  bool hasActiveOwnerDelete(String owner) =>
      _ownerFences[owner]?.isActive ?? false;

  /// Starts an owner-wide deletion fence across all refresh domains.
  /// Returns a scoped attempt token so concurrent aborts never release another
  /// active attempt or rewind its generation.
  OwnerDeleteToken beginOwnerDelete(String owner) {
    final fence = _ownerFences.putIfAbsent(owner, _OwnerDeleteFence.new);
    final previous = fence.generation;
    final bumped = !fence.isActive;
    if (bumped) {
      fence.generation++;
    }
    final attemptId = ++_nextDeleteAttemptId;
    fence.activeAttempts.add(attemptId);
    return OwnerDeleteToken._(
      ownerId: owner,
      attemptId: attemptId,
      previousGeneration: previous,
      bumpedGeneration: bumped,
    );
  }

  OperationStamp beginOwnerDeleteMutation(DataView view, RefreshDomain domain) {
    final state = _state(view.ownerId, domain);
    state.request++;
    return OperationStamp(
      view,
      null,
      domain,
      state.request,
      ++state.mutation,
      isMutation: true,
      isOwnerDelete: true,
      ownerDeleteGeneration: _ownerDeleteGeneration(view.ownerId),
    );
  }

  /// Releases only this definite pre-side-effect delete attempt. Never clears
  /// another active attempt, an already quarantined owner fence, or a bumped
  /// generation owned by another attempt.
  void abortPreSideEffectOwnerDelete(OwnerDeleteToken token) {
    final fence = _ownerFences[token.ownerId];
    if (fence == null) return;
    fence.activeAttempts.remove(token.attemptId);
    if (fence.isActive || fence.quarantined) return;
    if (token.bumpedGeneration &&
        fence.generation == token.previousGeneration + 1) {
      fence.generation = token.previousGeneration;
    }
  }

  void quarantineOwnerDelete(String owner, {OwnerDeleteToken? token}) {
    final fence = _ownerFences.putIfAbsent(owner, _OwnerDeleteFence.new);
    if (token != null && token.ownerId == owner) {
      fence.activeAttempts.remove(token.attemptId);
    }
    fence.quarantined = true;
    _quarantine(_state(owner, RefreshDomain.profile));
    _quarantine(_state(owner, RefreshDomain.workouts));
  }

  /// Clears active/quarantined flags after full remote+local deletion while
  /// keeping generation bumped so pre-delete stamps stay permanently stale.
  void completeOwnerDelete(String owner, {OwnerDeleteToken? token}) {
    final fence = _ownerFences.putIfAbsent(owner, _OwnerDeleteFence.new);
    if (token != null && token.ownerId == owner) {
      fence.activeAttempts.remove(token.attemptId);
    }
    if (fence.isActive) return;
    fence.quarantined = false;
  }

  @override
  OperationStamp beginRead(DataView view, RefreshDomain domain, {CycleKey? cycle}) {
    final state = _state(view.ownerId, domain);
    return OperationStamp(
      view,
      cycle,
      domain,
      ++state.request,
      state.mutation,
      ownerDeleteGeneration: _ownerDeleteGeneration(view.ownerId),
    );
  }

  @override
  OperationStamp beginMutation(DataView view, RefreshDomain domain) {
    final state = _state(view.ownerId, domain);
    state.request++;
    return OperationStamp(
      view,
      null,
      domain,
      state.request,
      ++state.mutation,
      isMutation: true,
      ownerDeleteGeneration: _ownerDeleteGeneration(view.ownerId),
    );
  }

  @override
  bool accepts(OperationStamp op, String featureOwner, {String? entityOwner}) {
    final state = _state(op.view.ownerId, op.domain);
    final deleteBlocked = !op.isOwnerDelete &&
        _isOwnerDeleteBlocked(op.view.ownerId, op.ownerDeleteGeneration);
    return !deleteBlocked &&
        sampler.accepts(op.view, featureOwner, entityOwner: entityOwner) &&
        op.request == state.request && op.mutation == state.mutation &&
        (op.cycle == null || (op.cycle!.ownerId == op.view.ownerId &&
            op.cycle!.ownerSegment == op.view.ownerSegment));
  }

  @override
  int mutationGeneration(String owner, RefreshDomain domain) => _state(owner, domain).mutation;

  bool isQuarantined(String owner, RefreshDomain domain) {
    final state = _state(owner, domain);
    final fence = _ownerFences[owner];
    final deleteFenced = fence != null && (fence.isActive || fence.quarantined);
    return deleteFenced || state.quarantined || state.nativeInFlight > 0;
  }

  void _quarantine(_LaneState state) {
    state.quarantined = true;
    state.quarantineRevision++;
  }

  @override
  Future<bool> reconcile(OperationStamp op, Future<bool> Function() establishCustody) {
    final state = _state(op.view.ownerId, op.domain);
    final reconciliation = state.tail.then((_) async {
      final fence = _ownerFences[op.view.ownerId];
      if (fence != null && (fence.isActive || fence.quarantined)) return false;
      if (!accepts(op, op.view.ownerId) || state.nativeInFlight != 0) return false;
      final revision = state.quarantineRevision;
      bool proven;
      try {
        proven = await establishCustody();
      } catch (_) {
        return false;
      }
      if (!proven || !accepts(op, op.view.ownerId) ||
          state.nativeInFlight != 0 || state.quarantineRevision != revision) {
        return false;
      }
      state.quarantined = false;
      return true;
    });
    state.tail = reconciliation.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return reconciliation;
  }

  @override
  Future<T?> readEligible<T>(OperationStamp op, Future<T?> Function() read) async {
    if (!accepts(op, op.view.ownerId) || isQuarantined(op.view.ownerId, op.domain)) return null;
    final result = await read();
    if (!accepts(op, op.view.ownerId) || isQuarantined(op.view.ownerId, op.domain)) return null;
    return result;
  }

  @override
  Future<PersistOutcome> admitWrite(OperationStamp op, Future<PersistOutcome> Function() issue) {
    final state = _state(op.view.ownerId, op.domain);
    final write = state.tail.then((_) async {
      final deleteBlocked = !op.isOwnerDelete &&
          _isOwnerDeleteBlocked(op.view.ownerId, op.ownerDeleteGeneration);
      final current = op.isMutation
          ? (!deleteBlocked && sampler.accepts(op.view, op.view.ownerId))
          : accepts(op, op.view.ownerId);
      if (!current || (state.quarantined && !op.isMutation)) return PersistOutcome.quarantined;
      state.nativeInFlight++;
      PersistOutcome result;
      try {
        result = await issue();
      } catch (_) {
        result = PersistOutcome.unknown;
      } finally {
        state.nativeInFlight--;
      }
      if (!accepts(op, op.view.ownerId) || result == PersistOutcome.unknown || result == PersistOutcome.quarantined) {
        _quarantine(state);
        return PersistOutcome.quarantined;
      }
      return result;
    });
    state.tail = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  @override
  void finishMutation(OperationStamp op, PersistOutcome outcome) {
    if (outcome == PersistOutcome.unknown || outcome == PersistOutcome.quarantined) {
      _quarantine(_state(op.view.ownerId, op.domain));
    }
  }
}
