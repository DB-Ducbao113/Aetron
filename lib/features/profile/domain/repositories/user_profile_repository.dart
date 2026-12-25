import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/core/services/app_refresh_coordinator.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';

class ProfileReadResult {
  const ProfileReadResult({
    required this.profile,
    required this.fetch,
    required this.persistence,
  });
  final UserProfile? profile;
  final FetchOutcome fetch;
  final PersistOutcome persistence;
}

abstract class UserProfileRepository {
  Future<ProfileReadResult> refreshProfile(OperationStamp stamp);
  Future<UserProfile?> fetchRemote(String userId);
  Future<void> saveRemote(UserProfile profile);
  Future<void> cacheLocal(UserProfile profile);
  Future<UserProfile?> getLocal(String userId);

  // Still needed for local checking
  Future<bool> hasProfile(String userId);

  Future<UserProfile?> getProfile(String userId);
  Future<void> updateProfile(UserProfile profile);
  Future<void> createProfile(UserProfile profile);
  Future<void> deleteAccount(String userId);
}
