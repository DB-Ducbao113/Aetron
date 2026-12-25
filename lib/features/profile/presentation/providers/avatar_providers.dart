import 'dart:async';
import 'dart:io';

import 'package:fitness_exercise_application/features/auth/presentation/widgets/auth_error_sanitizer.dart';

import 'package:fitness_exercise_application/core/constants/debug_config.dart';
import 'package:fitness_exercise_application/core/localization/app_translations.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_data_view.dart';
import 'package:fitness_exercise_application/features/profile/domain/entities/user_profile.dart';
import 'package:fitness_exercise_application/features/profile/data/datasources/remote/user_profile_remote_datasource.dart';
import 'package:fitness_exercise_application/features/profile/presentation/providers/user_profile_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const Object _avatarOverrideUnset = Object();
const Object _localAvatarOverrideUnset = Object();
const Object _localAvatarBytesOverrideUnset = Object();

class AvatarState {
  final DataView? ownerView;
  final bool isUploading;
  final String? errorMessage;
  final String? avatarUrlOverride;
  final bool hasAvatarUrlOverride;
  final String? localAvatarPathOverride;
  final Uint8List? localAvatarBytesOverride;

  const AvatarState({
    this.ownerView,
    this.isUploading = false,
    this.errorMessage,
    this.avatarUrlOverride,
    this.hasAvatarUrlOverride = false,
    this.localAvatarPathOverride,
    this.localAvatarBytesOverride,
  });

  AvatarState copyWith({
    DataView? ownerView,
    bool? isUploading,
    String? errorMessage,
    Object? avatarUrlOverride = _avatarOverrideUnset,
    bool? hasAvatarUrlOverride,
    Object? localAvatarPathOverride = _localAvatarOverrideUnset,
    Object? localAvatarBytesOverride = _localAvatarBytesOverrideUnset,
  }) => AvatarState(
    ownerView: ownerView ?? this.ownerView,
    isUploading: isUploading ?? this.isUploading,
    errorMessage: errorMessage,
    avatarUrlOverride: identical(avatarUrlOverride, _avatarOverrideUnset)
        ? this.avatarUrlOverride
        : avatarUrlOverride as String?,
    hasAvatarUrlOverride: hasAvatarUrlOverride ?? this.hasAvatarUrlOverride,
    localAvatarPathOverride:
        identical(localAvatarPathOverride, _localAvatarOverrideUnset)
        ? this.localAvatarPathOverride
        : localAvatarPathOverride as String?,
    localAvatarBytesOverride:
        identical(localAvatarBytesOverride, _localAvatarBytesOverrideUnset)
        ? this.localAvatarBytesOverride
        : localAvatarBytesOverride as Uint8List?,
  );

  String? resolveAvatarUrl(String? profileAvatarUrl) {
    return hasAvatarUrlOverride ? avatarUrlOverride : profileAvatarUrl;
  }
}

class AvatarDisplayState {
  final String? remoteUrl;
  final String? localPath;
  final Uint8List? localBytes;

  const AvatarDisplayState({this.remoteUrl, this.localPath, this.localBytes});

  bool get hasAvatar =>
      localBytes != null ||
      (localPath != null && localPath!.isNotEmpty) ||
      (remoteUrl != null && remoteUrl!.isNotEmpty);

  ImageProvider? get imageProvider {
    if (localBytes != null) {
      return MemoryImage(localBytes!);
    }
    if (localPath != null && localPath!.isNotEmpty) {
      if (kIsWeb) {
        return NetworkImage(localPath!);
      }
      return FileImage(File(localPath!));
    }
    if (remoteUrl != null && remoteUrl!.isNotEmpty) {
      return NetworkImage(remoteUrl!);
    }
    return null;
  }
}

final currentAvatarDisplayProvider = Provider<AvatarDisplayState>((ref) {
  final profileAvatarUrl = ref
      .watch(currentUserProfileProvider)
      .valueOrNull
      ?.avatarUrl;
  final avatarState = ref.watch(avatarUploadProvider);
  final owner = ref.watch(currentUserIdProvider);
  final current = owner == null
      ? null
      : ref.watch(refreshDataViewSamplerProvider).sample(owner);
  final stateView = avatarState.ownerView;
  final eligible =
      current != null &&
      stateView != null &&
      current.ownerId == stateView.ownerId &&
      current.ownerSegment == stateView.ownerSegment;

  return AvatarDisplayState(
    remoteUrl: eligible
        ? avatarState.resolveAvatarUrl(profileAvatarUrl)
        : profileAvatarUrl,
    localPath: eligible ? avatarState.localAvatarPathOverride : null,
    localBytes: eligible ? avatarState.localAvatarBytesOverride : null,
  );
});

final currentUserProfileProvider = Provider<AsyncValue<UserProfile?>>((ref) {
  if (kDebugBypassAuth) {
    final now = DateTime.now();
    return AsyncValue.data(
      UserProfile(
        id: 'debug-profile-1',
        userId: 'debug-user',
        weightKg: 68.0,
        heightCm: 175.0,
        legacyAge: 25,
        gender: 'male',
        createdAt: now.subtract(const Duration(days: 120)),
        updatedAt: now,
      ),
    );
  }
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) {
    return const AsyncValue.data(null);
  }
  final profile = ref.watch(userProfileProvider(userId));
  final value = profile.valueOrNull;
  final view = ref.watch(refreshDataViewSamplerProvider).sample(userId);
  if (value != null && !profileIsInCurrentSegment(value, view)) {
    return const AsyncValue.data(null);
  }
  return profile;
});

final avatarUploadProvider =
    StateNotifierProvider<AvatarUploadNotifier, AvatarState>((ref) {
      ref.watch(currentUserIdProvider);
      return AvatarUploadNotifier(ref);
    });

class AvatarUploadNotifier extends StateNotifier<AvatarState> {
  final Ref _ref;
  final ImagePicker _picker;
  final bool _isIOS;
  DataView? _operationView;

  AvatarUploadNotifier(this._ref, {ImagePicker? picker, bool? isIOS})
    : _picker = picker ?? ImagePicker(),
      _isIOS = isIOS ?? (!kIsWeb && Platform.isIOS),
      super(const AvatarState());

  bool _isActive(String userId) =>
      mounted &&
      _operationView != null &&
      _ref
          .read(refreshDataViewSamplerProvider)
          .accepts(_operationView!, userId);

  bool _sameSegment(String userId) {
    if (!mounted || _operationView == null) return false;
    final live = _ref.read(refreshDataViewSamplerProvider).sample(userId);
    return live != null && live.ownerSegment == _operationView!.ownerSegment;
  }

  Future<void> pickAndUpload(ImageSource source) async {
    if (!mounted || state.isUploading) return;
    final userId = _ref.read(supabaseClientProvider).auth.currentUser?.id;
    if (userId == null) return;
    _operationView = _ref.read(refreshDataViewSamplerProvider).sample(userId);
    if (_operationView == null) return;
    final profile = _ref.read(currentUserProfileProvider).valueOrNull;
    if (profile == null || profile.userId != userId) {
      final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
      state = state.copyWith(
        errorMessage: isVi
            ? 'Vui lòng hoàn tất hồ sơ trước khi đổi ảnh đại diện.'
            : 'Complete your profile before changing your photo.',
      );
      return;
    }

    final previousState = state;
    var profileUpdated = false;
    state = state.copyWith(
      isUploading: true,
      errorMessage: null,
      ownerView: _operationView,
    );
    try {
      final permissionError = await _requestImagePermission(source);
      if (!_isActive(userId)) return;
      if (permissionError != null) {
        state = state.copyWith(errorMessage: permissionError);
        return;
      }
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (!_isActive(userId) || picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!_isActive(userId)) return;
      state = state.copyWith(
        localAvatarPathOverride: picked.path,
        localAvatarBytesOverride: bytes,
        avatarUrlOverride: null,
        hasAvatarUrlOverride: false,
      );

      final remote = _ref.read(userProfileRemoteDataSourceProvider);
      final repository = _ref.read(userProfileRepositoryProvider);
      final publicUrl = await remote.uploadAvatarBytes(userId, bytes);
      if (!_isActive(userId)) return;
      await _syncRemoteAvatarUrl(
        remote,
        userId,
        publicUrl,
        previousAvatarUrl: profile.avatarUrl,
        onUpdated: () {
          profileUpdated = true;
          state = state.copyWith(
            avatarUrlOverride: publicUrl,
            hasAvatarUrlOverride: true,
            localAvatarPathOverride: null,
            localAvatarBytesOverride: null,
          );
        },
      );
      if (!_isActive(userId)) return;
      await repository.cacheLocal(
        profile.copyWith(avatarUrl: publicUrl, updatedAt: DateTime.now()),
      );
      if (!_isActive(userId)) return;
      _ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(
        avatarUrlOverride: publicUrl,
        hasAvatarUrlOverride: true,
        localAvatarPathOverride: null,
        localAvatarBytesOverride: null,
      );
    } catch (error) {
      if (!_isActive(userId)) return;
      state = (profileUpdated ? state : previousState).copyWith(
        errorMessage: switch (error) {
          StorageException e => _storageErrorMessage(e),
          PostgrestException e => _profileUpdateErrorMessage(e),
          _ => _unknownAvatarErrorMessage(
            error,
            fallback: _ref.read(appLanguageProvider) == AppLanguage.vi
                ? 'Không thể tải ảnh đại diện lên. Vui lòng thử lại.'
                : 'Could not upload your photo. Please try again.',
          ),
        },
      );
    } finally {
      if (_isActive(userId)) {
        state = state.copyWith(
          isUploading: false,
          errorMessage: state.errorMessage,
        );
      } else if (_sameSegment(userId)) {
        state = previousState;
      }
    }
  }

  Future<void> removeAvatar() async {
    if (!mounted || state.isUploading) return;
    final userId = _ref.read(supabaseClientProvider).auth.currentUser?.id;
    if (userId == null) return;
    _operationView = _ref.read(refreshDataViewSamplerProvider).sample(userId);
    if (_operationView == null) return;
    final profile = _ref.read(currentUserProfileProvider).valueOrNull;
    if (profile == null || profile.userId != userId) {
      final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
      state = state.copyWith(
        errorMessage: isVi
            ? 'Vui lòng hoàn tất hồ sơ trước khi đổi ảnh đại diện.'
            : 'Complete your profile before changing your photo.',
      );
      return;
    }
    final avatarUrl = state.resolveAvatarUrl(profile.avatarUrl);
    if (avatarUrl == null || avatarUrl.isEmpty) return;
    final previousState = state;
    state = state.copyWith(
      isUploading: true,
      errorMessage: null,
      ownerView: _operationView,
    );
    try {
      final remote = _ref.read(userProfileRemoteDataSourceProvider);
      final repository = _ref.read(userProfileRepositoryProvider);
      await _syncRemoteAvatarUrl(
        remote,
        userId,
        null,
        previousAvatarUrl: avatarUrl,
      );
      if (!_isActive(userId)) return;
      await repository.cacheLocal(
        profile.copyWith(avatarUrl: null, updatedAt: DateTime.now()),
      );
      if (!_isActive(userId)) return;
      _ref.invalidate(userProfileProvider(userId));
      state = state.copyWith(
        avatarUrlOverride: null,
        hasAvatarUrlOverride: true,
        localAvatarPathOverride: null,
        localAvatarBytesOverride: null,
      );
    } catch (error) {
      if (!_isActive(userId)) return;
      final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
      state = previousState.copyWith(
        isUploading: false,
        errorMessage: error is PostgrestException
            ? _profileUpdateErrorMessage(error)
            : _unknownAvatarErrorMessage(
                error,
                fallback: isVi
                    ? 'Không thể gỡ ảnh đại diện. Vui lòng thử lại.'
                    : 'Could not remove your photo. Please try again.',
              ),
      );
    } finally {
      if (_isActive(userId)) {
        state = state.copyWith(
          isUploading: false,
          errorMessage: state.errorMessage,
        );
      } else if (_sameSegment(userId)) {
        state = previousState;
      }
    }
  }

  Future<String?> _requestImagePermission(ImageSource source) async {
    if (kIsWeb) return null;
    final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;

    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (status.isGranted) return null;
      if (status.isPermanentlyDenied) {
        return isVi
            ? 'Quyền truy cập Camera bị chặn. Vui lòng bật lại trong Cài đặt.'
            : 'Camera access is blocked. Allow it in Settings.';
      }
      return isVi
          ? 'Cần quyền Camera để chụp ảnh đại diện mới.'
          : 'Camera access is needed to take a photo.';
    }

    if (_isIOS) {
      final ps = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          iosAccessLevel: IosAccessLevel.readWrite,
        ),
      );
      if (ps.isAuth || ps == PermissionState.limited) return null;

      final status = await Permission.photos.status;
      if (status.isPermanentlyDenied) {
        return isVi
            ? 'Quyền truy cập thư viện ảnh bị chặn. Vui lòng cấp quyền trong Cài đặt.'
            : 'Photo access is blocked. Allow access in Settings.';
      }
      return isVi
          ? 'Cần quyền truy cập ảnh để chọn ảnh đại diện.'
          : 'Photo access is needed to choose an image.';
    }

    return null;
  }

  String _storageErrorMessage(StorageException error) {
    final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
    final message = error.message.toLowerCase();
    if (message.contains('row-level security') ||
        message.contains('not allowed') ||
        message.contains('unauthorized')) {
      return isVi
          ? 'Tải ảnh đại diện bị chặn lúc này. Vui lòng đăng nhập lại.'
          : 'Photo upload is blocked right now. Please sign in again.';
    }
    if (message.contains('bucket')) {
      return isVi
          ? 'Bộ nhớ lưu ảnh chưa sẵn sàng. Vui lòng thử lại sau.'
          : 'Photo storage is not ready yet. Please try again later.';
    }
    return isVi
        ? 'Không thể tải ảnh đại diện lên.'
        : 'Could not upload your photo.';
  }

  String _profileUpdateErrorMessage(PostgrestException error) {
    final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
    final message = error.message.toLowerCase();
    if (message.contains('row-level security') ||
        message.contains('permission')) {
      return isVi
          ? 'Không thể cập nhật hồ sơ của bạn lúc này.'
          : 'Your profile could not be updated right now.';
    }
    return isVi
        ? 'Không thể cập nhật ảnh đại diện.'
        : 'Could not update your profile photo.';
  }

  String _unknownAvatarErrorMessage(Object error, {required String fallback}) {
    final isVi = _ref.read(appLanguageProvider) == AppLanguage.vi;
    final message = error.toString();
    if (message.contains('PathAccessException') ||
        message.contains('FileSystemException')) {
      return isVi
          ? 'Không thể đọc tệp ảnh đã chọn. Vui lòng chọn ảnh khác.'
          : 'Could not read the selected photo. Please choose another image.';
    }
    if (message.toLowerCase().contains('network') ||
        message.toLowerCase().contains('socket')) {
      return isVi
          ? 'Lỗi kết nối mạng khi tải ảnh. Vui lòng thử lại.'
          : 'Network error while updating your photo. Please try again.';
    }
    return localizedAuthFailure(message, isVi: isVi, fallback: fallback);
  }

  Future<void> _syncRemoteAvatarUrl(
    UserProfileRemoteDataSource remoteDatasource,
    String userId,
    String? avatarUrl, {
    String? previousAvatarUrl,
    VoidCallback? onUpdated,
  }) async {
    if (!_isActive(userId)) return;
    await remoteDatasource.updateAvatarUrl(userId, avatarUrl);
    if (!_isActive(userId)) return;
    onUpdated?.call();
    if (previousAvatarUrl != null && previousAvatarUrl.isNotEmpty) {
      await remoteDatasource.deleteAvatarObject(
        userId,
        avatarUrl: previousAvatarUrl,
      );
    }
  }
}
