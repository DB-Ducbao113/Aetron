import 'dart:io';
import 'dart:async';
// Supabase's transport exposes ClientException from its pinned HTTP dependency.
// ignore: depend_on_referenced_packages
import 'package:http/http.dart' as http;
import 'package:fitness_exercise_application/core/services/session_revocation_guard.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:fitness_exercise_application/features/profile/data/models/user_profile_model.dart';
import 'package:fitness_exercise_application/core/constants/db_tables.dart';
import 'package:fitness_exercise_application/core/utils/date_time_helper.dart';

/// Definite zero-side-effect mismatch detected before avatar storage or RPC
/// deletion begins. Subclasses [StateError] to preserve existing contracts.
final class PreDeleteOwnerMismatchError extends StateError {
  PreDeleteOwnerMismatchError(super.message);
}

class UserProfileRemoteDataSource {
  final SupabaseClient _supabase;

  UserProfileRemoteDataSource(this._supabase);

  static final _preDeletionFailures = Expando<bool>();
  static final _rpcFailures = Expando<bool>();

  /// Transport admission failures and failures before the destructive RPC.
  static bool isDefinitePreDeletionFailure(Object error) =>
      error is! TimeoutException &&
      _rpcFailures[error] != true &&
      (_preDeletionFailures[error] == true ||
          error is SocketException ||
          error is http.ClientException);

  Future<void> handleSessionError(
    Object error,
    String userId, {
    Future<void> Function(String)? onDeleted,
  }) => SessionRevocationGuard(
    _supabase.auth,
    onDeleted: onDeleted,
  ).rethrowIfRevoked(error, userId);

  Future<void> verifyActiveSession(
    String userId, {
    Future<void> Function(String)? onDeleted,
  }) => SessionRevocationGuard(
    _supabase.auth,
    onDeleted: onDeleted,
  ).verifyActiveSession(userId);

  Future<void> verifyActiveUser(String userId) async {
    final response = await _supabase.auth.getUser().timeout(
      SessionRevocationGuard.verificationTimeout,
    );
    if (_supabase.auth.currentUser?.id != userId ||
        response.user?.id != userId) {
      throw StateError('Profile lifecycle requires a verified account');
    }
  }

  Future<UserProfileModel?> getProfile(String userId) async {
    final response = await _supabase
        .from(DbTables.userProfiles)
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    if (response == null) return null;

    final rawHeightCm = response['height_cm'];
    final rawHeightM = response['height_m'];
    final heightCm = rawHeightCm != null
        ? (rawHeightCm as num).toDouble()
        : ((rawHeightM as num?)?.toDouble() ?? 0) * 100.0;
    final dateOfBirth = DateTimeHelper.tryParseIsoDate(
      response['date_of_birth'],
    );
    final legacyAge = (response['age'] as num?)?.toInt() ?? 0;
    final storedAvatar = response['avatar_url'] as String?;
    final avatarPath = avatarStoragePathFromValue(storedAvatar);
    String? signedAvatarUrl;
    if (avatarPath != null) {
      try {
        signedAvatarUrl = await _supabase.storage
            .from('avatars')
            .createSignedUrl(avatarPath, 7 * 24 * 60 * 60);
      } catch (_) {
        signedAvatarUrl = null;
      }
    }

    return UserProfileModel(
      id: response['id'] as String,
      userId: response['user_id'] as String,
      weightKg: (response['weight_kg'] as num).toDouble(),
      heightCm: heightCm,
      dateOfBirth: dateOfBirth,
      legacyAge: legacyAge,
      gender: (response['gender'] as String?) ?? '',
      createdAt: DateTime.parse(response['created_at'] as String),
      updatedAt: DateTime.parse(response['updated_at'] as String),
      avatarUrl: signedAvatarUrl,
    );
  }

  Future<void> createProfile(UserProfileModel profile) async {
    await _supabase.from(DbTables.userProfiles).upsert({
      'id': profile.id,
      'user_id': profile.userId,
      'weight_kg': profile.weightKg,
      'height_cm': profile.heightCm,
      'date_of_birth': DateTimeHelper.toIsoDateOnly(profile.dateOfBirth),
      'gender': profile.gender,
      'avatar_url': avatarStoragePathFromValue(profile.avatarUrl),
      'created_at': profile.createdAt.toIso8601String(),
      'updated_at': profile.updatedAt.toIso8601String(),
    }, onConflict: 'user_id');
  }

  Future<void> updateProfile(UserProfileModel profile) async {
    final updated = await _supabase
        .from(DbTables.userProfiles)
        .update({
          'weight_kg': profile.weightKg,
          'height_cm': profile.heightCm,
          'date_of_birth': DateTimeHelper.toIsoDateOnly(profile.dateOfBirth),
          'gender': profile.gender,
          'avatar_url': avatarStoragePathFromValue(profile.avatarUrl),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('user_id', profile.userId)
        .select('user_id')
        .maybeSingle();
    if (updated == null || updated['user_id'] != profile.userId) {
      throw ProfileUpdateRowMissingError(
        'Profile update did not return the requested user row.',
      );
    }
  }

  /// Upload [imageBytes] or [imageFile] to a fresh Supabase Storage object.
  /// Returns a short-lived signed URL for the uploaded private image.
  Future<String> uploadAvatarBytes(String userId, Uint8List imageBytes) async {
    if (!isValidAvatarJpeg(imageBytes)) {
      throw const FormatException(
        'Avatar must be a valid JPEG no larger than 5 MiB.',
      );
    }
    final version = DateTime.now().millisecondsSinceEpoch;
    final storagePath = '$userId/avatar-$version.jpg';
    final bucket = _supabase.storage.from('avatars');
    const fileOptions = FileOptions(contentType: 'image/jpeg', upsert: true);

    await bucket.uploadBinary(
      storagePath,
      imageBytes,
      fileOptions: fileOptions,
    );
    return bucket.createSignedUrl(storagePath, 7 * 24 * 60 * 60);
  }

  Future<String> uploadAvatar(String userId, File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return uploadAvatarBytes(userId, bytes);
  }

  /// Persist [avatarUrl] to user_profiles.avatar_url in the database.
  Future<void> updateAvatarUrl(String userId, String? avatarUrl) async {
    await _supabase
        .from(DbTables.userProfiles)
        .update({
          'avatar_url': avatarStoragePathFromValue(avatarUrl),
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('user_id', userId);
  }

  /// Remove the current stored avatar object when storage allows it.
  Future<void> deleteAvatarObject(String userId, {String? avatarUrl}) async {
    {
      final bucket = _supabase.storage.from('avatars');
      final storagePath = avatarStoragePathFromValue(avatarUrl);
      if (storagePath != null) {
        await bucket.remove([storagePath]);
        return;
      }

      // A null URL is used by account/avatar deletion. Remove the complete
      // tenant folder so old versioned uploads cannot survive the deletion.
      for (var page = 0; page < 100; page++) {
        final objects = await bucket.list(
          path: userId,
          searchOptions: const SearchOptions(limit: 100),
        );
        if (objects.isEmpty) return;
        await bucket.remove(
          objects.map((object) => '$userId/${object.name}').toList(),
        );
        if (objects.length < 100) return;
      }
      throw StateError('Avatar cleanup exceeded its batch limit');
    }
  }

  /// Clear avatar URL from profile and remove the current stored avatar.
  Future<void> clearAvatar(String userId) async {
    await updateAvatarUrl(userId, null);
    await deleteAvatarObject(userId);
  }

  /// Verifies the active transport session matches [userId] without issuing I/O.
  Session assertPreDeleteSession(String userId) {
    final session = _supabase.auth.currentSession;
    if (session == null ||
        session.user.id != userId ||
        _supabase.auth.currentUser?.id != userId) {
      throw PreDeleteOwnerMismatchError('Account changed before deletion');
    }
    return session;
  }

  /// Delete the requested owner's data atomically through the canonical RPC.
  Future<void> deleteAllUserData(String userId) async {
    late final Session session;
    try {
      session = assertPreDeleteSession(userId);

      await deleteAvatarObject(userId);
      if (_supabase.auth.currentUser?.id != userId) {
        throw StateError('Account changed during deletion');
      }
    } catch (error) {
      _preDeletionFailures[error] = true;
      rethrow;
    }

    // The RPC deletes auth.uid(). Pin its credential to the initiating owner,
    // including an account change while the HTTP auth client awaits a token.
    // A missing RPC/network error must never become a partial table-only wipe.
    try {
      await _supabase
          .rpc('delete_user_account')
          .setHeader('Authorization', 'Bearer ${session.accessToken}');
    } catch (error) {
      if (error is PostgrestException &&
          const {
            'PGRST202',
            'PGRST301',
            '42883',
            '42501',
          }.contains(error.code)) {
        _preDeletionFailures[error] = true;
      } else {
        // A transport failure after RPC admission cannot establish rollback.
        _rpcFailures[error] = true;
      }
      rethrow;
    }
  }

  Future<void> signOutIfCurrentUser(String userId) async {
    if (_supabase.auth.currentUser?.id == userId) {
      await _supabase.auth.signOut(scope: SignOutScope.local);
    }
  }
}

bool isValidAvatarJpeg(Uint8List bytes) {
  return bytes.length >= 4 &&
      bytes.length <= 5 * 1024 * 1024 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
}

String? avatarStoragePathFromValue(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final trimmed = value.trim();
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;

  String candidate;
  if (uri.hasScheme) {
    if (uri.scheme != 'https') return null;
    final index = uri.pathSegments.indexOf('avatars');
    if (index < 0 || index + 1 >= uri.pathSegments.length) return null;
    candidate = uri.pathSegments
        .skip(index + 1)
        .map(Uri.decodeComponent)
        .join('/');
  } else {
    candidate = trimmed;
  }
  if (!RegExp(r'^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$').hasMatch(candidate)) {
    return null;
  }
  return candidate;
}
