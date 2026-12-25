import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';

/// Decouples feature mutation notifications from the composition-root refresh
/// coordinator so `core/` and `features/` never depend on `lib/app/`.
final class RefreshMutationHub {
  void Function(OperationStamp op)? _listener;

  void attach(void Function(OperationStamp op) listener) {
    _listener = listener;
  }

  void detach(void Function(OperationStamp op) listener) {
    if (identical(_listener, listener)) _listener = null;
  }

  void notify(OperationStamp op) => _listener?.call(op);
}

final refreshMutationHubProvider = Provider<RefreshMutationHub>(
  (ref) => RefreshMutationHub(),
);

final refreshDataViewSamplerProvider = Provider<DataViewSampler>((ref) {
  final auth = ref.watch(supabaseClientProvider).auth;
  final sampler = LiveDataViewSampler(
    () => auth.currentSession,
    () => auth.currentUser?.id,
  );
  final subscription = auth.onAuthStateChange.listen(
    (_) => sampler.onSdkEvent(),
  );
  ref.onDispose(() => unawaited(subscription.cancel()));
  return sampler;
});

// The registry has its own app lifetime; invalidating the public lane provider
// does not discard outstanding native writes or quarantines.
final _refreshLaneRegistryProvider = Provider<OwnerDomainLane>(
  (ref) => SharedOwnerDomainLane(ref.watch(refreshDataViewSamplerProvider)),
);
final refreshOwnerDomainLaneProvider = Provider<OwnerDomainLane>(
  (ref) => ref.watch(_refreshLaneRegistryProvider),
);

// Exposes cycle publications to UI without starting a refresh.
final appRefreshStateStoreProvider = StateProvider<RefreshResult?>(
  (ref) => null,
);
final appRefreshStateProvider = Provider<RefreshResult?>(
  (ref) => ref.watch(appRefreshStateStoreProvider),
);
