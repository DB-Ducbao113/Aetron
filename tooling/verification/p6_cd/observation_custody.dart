import 'dart:convert';

import 'package:fitness_exercise_application/features/workout/data/local/schema/local_gps_point.dart';
import 'package:isar/isar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

part 'observation_custody.g.dart';

@collection
class ReviewGpsObservation {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String eventId;

  @Index()
  late String ownerId;

  late String workoutId;
  late int localRawId;
  DateTime? receivedAt;
  late String clockBasis;
  late String admission;
  late bool recovery;
  String? remoteRawId;
}

@collection
class ReviewGpsClosure {
  Id id = Isar.autoIncrement;

  @Index(unique: true)
  late String ownerWorkoutKey;
}

typedef ReviewRpc =
    Future<Object?> Function(String procedure, Map<String, Object?> parameters);

/// Inactive adapter. Call [capture] as the raw custody writer when evaluating
/// this prototype. Earlier legacy raw rows never acquire fabricated events.
class ReviewObservationCustody {
  ReviewObservationCustody(this._isar, this._rpc);

  factory ReviewObservationCustody.supabase(Isar isar, SupabaseClient client) {
    return ReviewObservationCustody(
      isar,
      (procedure, parameters) => client.rpc(procedure, params: parameters),
    );
  }

  final Isar _isar;
  final ReviewRpc _rpc;

  Future<String> capture({
    required String ownerId,
    required LocalGPSPoint point,
    required DateTime? receivedAt,
    required String clockBasis,
    required String admission,
    required bool recovery,
  }) async {
    if (ownerId.isEmpty ||
        point.sessionId.isEmpty ||
        point.id != Isar.autoIncrement ||
        point.isSynced) {
      throw ArgumentError('New owned custody row required');
    }
    final eventId = const Uuid().v4();
    final closureKey = jsonEncode([ownerId, point.sessionId]);
    await _isar.writeTxn(() async {
      if (await _isar.reviewGpsClosures.getByOwnerWorkoutKey(closureKey) !=
          null) {
        throw StateError('Local workout observation custody is closed');
      }
      final rawId = await _isar.localGPSPoints.put(point);
      await _isar.reviewGpsObservations.put(
        ReviewGpsObservation()
          ..eventId = eventId
          ..ownerId = ownerId
          ..workoutId = point.sessionId
          ..localRawId = rawId
          ..receivedAt = receivedAt?.toUtc()
          ..clockBasis = clockBasis
          ..admission = admission
          ..recovery = recovery,
      );
    });
    return eventId;
  }

  Future<List<ReviewGpsObservation>> _workout(
    String ownerId,
    String workoutId,
  ) async {
    final records = await _isar.reviewGpsObservations
        .filter()
        .ownerIdEqualTo(ownerId)
        .workoutIdEqualTo(workoutId)
        .findAll();
    return records;
  }

  Future<void> upload(String ownerId, String workoutId) async {
    final snapshot = await _workout(ownerId, workoutId);
    for (final event in snapshot.where((item) => item.remoteRawId == null)) {
      final raw = await _isar.localGPSPoints.get(event.localRawId);
      if (raw != null &&
          raw.isSynced &&
          (await _isar.reviewGpsObservations.get(event.id))?.remoteRawId !=
              null) {
        continue;
      }
      if (raw == null || raw.sessionId != workoutId || raw.isSynced) {
        throw StateError('Local custody identity unavailable');
      }
      final receipt = await _rpc('p6_review_upload_observation', {
        'workout': workoutId,
        'observation_id': event.eventId,
        'capture_wire': raw.timestamp.toUtc().toIso8601String(),
        'receipt_wire': event.receivedAt?.toUtc().toIso8601String(),
        'lat': raw.latitude,
        'lon': raw.longitude,
        'height': raw.altitude,
        'ground_speed': raw.speed,
        'horizontal_accuracy': raw.accuracy,
        'course': raw.heading,
        'source_tag': raw.deviceSource,
        'clock': event.clockBasis,
        'admission_state': event.admission,
        'is_recovery': event.recovery,
      });
      if (receipt is! Map ||
          receipt['workout_id'] != workoutId ||
          receipt['event_id'] != event.eventId ||
          receipt['capture_us'] !=
              raw.timestamp.microsecondsSinceEpoch.toString() ||
          receipt['latitude'] != raw.latitude ||
          receipt['longitude'] != raw.longitude ||
          receipt['raw_id'] is! String ||
          !RegExp(r'^[1-9]\d*$').hasMatch(receipt['raw_id'] as String)) {
        throw StateError('Receipt does not acknowledge submitted identity');
      }
      final remoteRawId = receipt['raw_id'] as String;
      await _isar.writeTxn(() async {
        final current = await _isar.reviewGpsObservations.get(event.id);
        final localPoint = await _isar.localGPSPoints.get(event.localRawId);
        if (current == null ||
            current.eventId != event.eventId ||
            current.localRawId != event.localRawId ||
            current.ownerId != ownerId ||
            current.workoutId != workoutId ||
            localPoint == null ||
            localPoint.sessionId != workoutId ||
            !localPoint.timestamp.isAtSameMomentAs(raw.timestamp) ||
            localPoint.latitude != raw.latitude ||
            localPoint.longitude != raw.longitude ||
            localPoint.altitude != raw.altitude ||
            localPoint.speed != raw.speed ||
            localPoint.accuracy != raw.accuracy ||
            localPoint.heading != raw.heading ||
            localPoint.deviceSource != raw.deviceSource ||
            (current.remoteRawId != null &&
                current.remoteRawId != remoteRawId)) {
          throw StateError('Local observation changed during upload');
        }
        await _isar.reviewGpsObservations.put(
          current..remoteRawId = remoteRawId,
        );
        await _isar.localGPSPoints.put(localPoint..isSynced = true);
      });
    }
  }

  Future<List<Map<String, Object?>>?> closeAndSeal(
    String ownerId,
    String workoutId,
  ) async {
    final closureKey = jsonEncode([ownerId, workoutId]);
    final items = await _isar.writeTxn(() async {
      if (await _isar.reviewGpsClosures.getByOwnerWorkoutKey(closureKey) ==
          null) {
        await _isar.reviewGpsClosures.put(
          ReviewGpsClosure()..ownerWorkoutKey = closureKey,
        );
      }
      return _workout(ownerId, workoutId);
    });
    if (items.any((item) => item.remoteRawId == null)) return null;
    final members = [
      for (final item in items)
        {'event_id': item.eventId, 'raw_id': item.remoteRawId},
    ];
    final sealed = await _rpc('p6_review_seal_observations', {
      'workout': workoutId,
      'expected_members': members,
    });
    return sealed == true ? members : null;
  }
}
