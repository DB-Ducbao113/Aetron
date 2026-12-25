import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/domain/entities/workout_session.dart';

enum FieldMetadataState { eligible, unavailable, invalidated }

final class EligibleFieldMetadata {
  const EligibleFieldMetadata({required this.session, required this.isSynced});
  final WorkoutSession session;
  final bool isSynced;
}

final class FieldMetadataResult {
  const FieldMetadataResult(this.state, {this.value});
  final FieldMetadataState state;
  final EligibleFieldMetadata? value;
}

/// Owner-bound local checkpoint store used when active auth switches away
/// during an active/paused recording so the original owner's local recovery
/// snapshot can still be durably saved unless that owner is deletion-fenced.
abstract interface class RecordingCheckpointLocalStore {
  Future<void> cacheRecordingCheckpointLocal(
    WorkoutSession session, {
    required String ownerUserId,
  });
}

abstract class WorkoutRepository {
  Future<FieldMetadataResult> readEligibleFieldMetadata({
    required OperationStamp stamp,
    required String featureOwner,
    required String workoutId,
  });

  Future<void> saveSessionRemote(WorkoutSession session);
  Future<void> cacheSessionLocal(
    WorkoutSession session, {
    bool isSynced = false,
  });
  Future<List<WorkoutSession>> fetchSessionsRemote(String userId);
  Future<List<WorkoutSession>> getSessionsLocal(String userId);
  Future<void> replaceLocalCache(String userId, List<WorkoutSession> sessions);

  // Keep for active use
  Future<List<WorkoutSession>> getSessionsByType(String activityType);
  Future<WorkoutSession?> getSessionById(String sessionId);
  Future<void> deleteSession(String sessionId);
  Future<void> deleteAllSessions(String userId);
  Future<void> syncPendingData();
  Future<bool> syncRouteMatchResult(String sessionId);

  /// Hydrates cloud history while preserving pending local evidence.
  Future<void> syncFromCloud();

  /// Whether a session carries non-zero measurable workout data eligible for upload.
  static bool hasUploadableMetrics(WorkoutSession session) =>
      session.durationSec > 0 || session.distanceKm > 0 || session.steps > 0;
}

/// Optional repository capability exposing the earliest pending sync retry deadline.
abstract interface class PendingSyncScheduleReader {
  Future<DateTime?> nextPendingSyncAttempt(String userId);
}
