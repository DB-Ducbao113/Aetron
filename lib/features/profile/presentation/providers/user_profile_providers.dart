import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/domain/repositories/user_profile_repository.dart';
import 'package:fitness_exercise_application/features/profile/data/repositories/user_profile_repository_impl.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/local/user_profile_local_datasource.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';

part 'user_profile_providers.g.dart';

final Expando<DataView> _profileViews = Expando<DataView>();

bool profileIsInCurrentSegment(UserProfile profile, DataView? current) {
  final captured = _profileViews[profile];
  return current != null &&
      captured != null &&
      current.ownerId == profile.userId &&
      captured.ownerId == current.ownerId &&
      captured.ownerSegment == current.ownerSegment;
}

// Local DataSource Provider
@riverpod
UserProfileLocalDataSource userProfileLocalDataSource(
  UserProfileLocalDataSourceRef ref,
) {
  return UserProfileLocalDataSource(ref.watch(databaseHelperProvider));
}

// Remote DataSource Provider
@riverpod
UserProfileRemoteDataSource userProfileRemoteDataSource(
  UserProfileRemoteDataSourceRef ref,
) {
  return UserProfileRemoteDataSource(ref.watch(supabaseClientProvider));
}

// Repository Provider
@riverpod
UserProfileRepository userProfileRepository(UserProfileRepositoryRef ref) {
  return UserProfileRepositoryImpl(
    ref.watch(userProfileLocalDataSourceProvider),
    ref.watch(userProfileRemoteDataSourceProvider),
    sampler: ref.watch(refreshDataViewSamplerProvider),
    lane: ref.watch(refreshOwnerDomainLaneProvider),
  );
}

// Get User Profile Provider
@riverpod
Future<UserProfile?> userProfile(UserProfileRef ref, String userId) async {
  ref.watch(authStateChangesProvider);
  final repository = ref.watch(userProfileRepositoryProvider);
  final sampler = ref.watch(refreshDataViewSamplerProvider);
  final view = sampler.sample(userId);
  if (view == null) throw StateError('Profile view unavailable');
  final profile = await repository
      .getProfile(userId)
      .timeout(const Duration(seconds: 10));
  if (!sampler.accepts(view, userId, entityOwner: profile?.userId)) {
    throw StateError('Profile view changed');
  }
  if (profile != null) _profileViews[profile] = view;
  return profile;
}

// Check if user has profile
@riverpod
Future<bool> hasUserProfile(HasUserProfileRef ref, String userId) async {
  final repository = ref.watch(userProfileRepositoryProvider);
  return await repository
      .hasProfile(userId)
      .timeout(const Duration(seconds: 10));
}
