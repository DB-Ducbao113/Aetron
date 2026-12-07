import 'package:fitness_exercise_application/core/constants/db_tables.dart';
import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const int _kRawTrackingInsertChunkSize = 250;
// Keep the PostgREST filter URL bounded while verifying persisted identities.
const int _kRawTrackingAckChunkSize = 32;
const _kRawTrackingRequestTimeout = Duration(seconds: 30);

final rawTrackingRemoteDataSourceProvider =
    Provider<RawTrackingRemoteDataSource>((ref) {
      final supabase = ref.watch(supabaseClientProvider);
      return RawTrackingRemoteDataSource(supabase);
    });

class RawGpsPointPayload {
  final String workoutId;
  final DateTime timestamp;
  final DateTime? receivedAt;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? speed;
  final double? accuracy;
  final double? heading;
  final double? headingAccuracy;
  final double? speedAccuracy;
  final double? altitudeAccuracy;
  final bool? isMocked;
  final String? deviceSource;

  const RawGpsPointPayload({
    required this.workoutId,
    required this.timestamp,
    this.receivedAt,
    required this.latitude,
    required this.longitude,
    this.altitude,
    this.speed,
    this.accuracy,
    this.heading,
    this.headingAccuracy,
    this.speedAccuracy,
    this.altitudeAccuracy,
    this.isMocked,
    this.deviceSource,
  });

  Map<String, dynamic> toJson() {
    return {
      'workout_id': workoutId,
      'timestamp': timestamp.toUtc().toIso8601String(),
      'received_at': receivedAt?.toUtc().toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'speed': speed,
      'accuracy': accuracy,
      'heading': heading,
      'heading_accuracy': headingAccuracy,
      'speed_accuracy': speedAccuracy,
      'altitude_accuracy': altitudeAccuracy,
      'is_mocked': isMocked,
      'device_source': deviceSource,
    };
  }
}

class RawStepIntervalPayload {
  final String workoutId;
  final DateTime intervalStart;
  final DateTime intervalEnd;
  final int stepsCount;
  final String? deviceSource;

  const RawStepIntervalPayload({
    required this.workoutId,
    required this.intervalStart,
    required this.intervalEnd,
    required this.stepsCount,
    this.deviceSource,
  });

  Map<String, dynamic> toJson() {
    return {
      'workout_id': workoutId,
      'interval_start': intervalStart.toUtc().toIso8601String(),
      'interval_end': intervalEnd.toUtc().toIso8601String(),
      'steps_count': stepsCount,
      'device_source': deviceSource,
    };
  }
}

class RawTrackingRemoteDataSource {
  final SupabaseClient _supabase;

  RawTrackingRemoteDataSource(this._supabase);

  Future<void> saveRawGpsPoints(List<RawGpsPointPayload> points) {
    return _insertChunked(
      table: DbTables.rawGpsPoints,
      rows: points.map((point) => point.toJson()).toList(growable: false),
      debugLabel: 'raw GPS points',
      onConflict: 'workout_id,timestamp,latitude,longitude',
      timestampColumn: 'timestamp',
    );
  }

  Future<void> saveRawStepIntervals(List<RawStepIntervalPayload> intervals) {
    return _insertChunked(
      table: DbTables.rawStepIntervals,
      rows: intervals
          .map((interval) => interval.toJson())
          .toList(growable: false),
      debugLabel: 'raw step intervals',
      onConflict: 'workout_id,interval_start,interval_end',
      timestampColumn: 'interval_start',
    );
  }

  Future<void> _insertChunked({
    required String table,
    required List<Map<String, dynamic>> rows,
    required String debugLabel,
    required String onConflict,
    required String timestampColumn,
  }) async {
    if (rows.isEmpty) return;
    final ownerId = _supabase.auth.currentUser?.id;
    void requireOwner() {
      if (ownerId == null || _supabase.auth.currentUser?.id != ownerId) {
        throw StateError('Raw tracking requires the original active account');
      }
    }

    requireOwner();
    final workoutId = rows.first['workout_id'] as String;
    if (rows.any((row) => row['workout_id'] != workoutId)) {
      throw StateError('Raw tracking batch contains multiple workout IDs');
    }
    final identityColumns = onConflict.split(',');

    for (var i = 0; i < rows.length; i += _kRawTrackingInsertChunkSize) {
      final end = (i + _kRawTrackingInsertChunkSize < rows.length)
          ? i + _kRawTrackingInsertChunkSize
          : rows.length;
      final chunk = rows.sublist(i, end);

      try {
        requireOwner();
        if (timestampColumn == 'timestamp') {
          // PostgREST's JSON float output need not round-trip the stored
          // binary64 bits. Compare the submitted identities in PostgreSQL
          // and acknowledge only the exact input ordinals returned under RLS.
          await _supabase
              .from(table)
              .upsert(chunk, onConflict: onConflict, ignoreDuplicates: true)
              .timeout(_kRawTrackingRequestTimeout);
          requireOwner();
          final matches = await _supabase
              .rpc(
                'verify_raw_gps_identities',
                params: {
                  'p_workout_id': workoutId,
                  'p_identities': [
                    for (final row in chunk)
                      {
                        'timestamp': row['timestamp'],
                        'latitude': row['latitude'],
                        'longitude': row['longitude'],
                      },
                  ],
                },
              )
              .timeout(_kRawTrackingRequestTimeout);
          requireOwner();
          final ordinals = (matches as List)
              .map((row) => (row as Map)['ordinal'])
              .toSet();
          if (ordinals.length != chunk.length ||
              !List.generate(
                chunk.length,
                (index) => index + 1,
              ).every(ordinals.contains)) {
            throw StateError('Raw GPS identity acknowledgement incomplete');
          }
          continue;
        }
        final inserted = await _supabase
            .from(table)
            .upsert(chunk, onConflict: onConflict, ignoreDuplicates: true)
            .select(onConflict)
            .timeout(_kRawTrackingRequestTimeout);
        requireOwner();
        final insertedKeys = inserted
            .map((row) => _identity(row, identityColumns))
            .toSet();
        // A successful write (including ON CONFLICT DO NOTHING) does not
        // establish which identities exist. Verify through the same RLS-scoped
        // client; failure leaves the entire local chunk eligible for retry.
        final unconfirmed = chunk
            .where(
              (row) => !insertedKeys.contains(_identity(row, identityColumns)),
            )
            .toList(growable: false);
        for (
          var j = 0;
          j < unconfirmed.length;
          j += _kRawTrackingAckChunkSize
        ) {
          final expected = unconfirmed.sublist(
            j,
            (j + _kRawTrackingAckChunkSize).clamp(0, unconfirmed.length),
          );
          final timestamps = expected
              .map((row) => row[timestampColumn] as String)
              .toSet()
              .toList();
          requireOwner();
          final persisted = await _supabase
              .from(table)
              .select(onConflict)
              .eq('workout_id', workoutId)
              .inFilter(timestampColumn, timestamps)
              .timeout(_kRawTrackingRequestTimeout);
          requireOwner();
          final actualKeys = persisted
              .map((row) => _identity(row, identityColumns))
              .toSet();
          final expectedKeys = expected
              .map((row) => _identity(row, identityColumns))
              .toSet();
          final missing = expectedKeys.difference(actualKeys).length;
          if (missing != 0) {
            throw StateError(
              'Raw tracking acknowledgement incomplete for $table: '
              '$missing of ${expectedKeys.length} identities missing',
            );
          }
        }
      } on PostgrestException catch (e) {
        debugPrint(
          '[RawTrackingRemoteDataSource] save $debugLabel failed '
          '(workout=$workoutId, batch=${chunk.length}, code=${e.code})',
        );
        rethrow;
      } catch (e) {
        debugPrint(
          '[RawTrackingRemoteDataSource] save $debugLabel failed '
          '(workout=$workoutId, batch=${chunk.length}, type=${e.runtimeType})',
        );
        rethrow;
      }
    }
  }

  // PostgreSQL timestamptz can return an equivalent offset or fractional
  // representation. Compare the full UTC microsecond instant, never rounded
  // coordinates, row counts, or an upper timestamp boundary.
  static Object _identity(Map<String, dynamic> row, List<String> columns) {
    final workout = row['workout_id'] as String;
    int instant(String field) =>
        DateTime.parse(row[field] as String).microsecondsSinceEpoch;
    if (columns.contains('latitude')) {
      return (
        workout,
        instant('timestamp'),
        (row['latitude'] as num).toDouble(),
        (row['longitude'] as num).toDouble(),
      );
    }
    return (workout, instant('interval_start'), instant('interval_end'));
  }
}
