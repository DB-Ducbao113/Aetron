import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_mode.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/trajectory_preprocessing/kinematic_limits.dart';
import 'package:geolocator/geolocator.dart';

/// All values are captured before entering the exclusive canonical ledger.
/// The caller cannot bypass an unsuccessful credit to append route metres.
final class RecordGpsCreditRequest {
  const RecordGpsCreditRequest({
    required this.position,
    required this.proposedMeters,
    required this.breakRoute,
    required this.gpsGapDurationSec,
    required this.speedDistanceMeters,
    required this.recoveringFromSteps,
    required this.precedingStationaryFix,
    required this.lastAcceptedCapture,
    required this.rawGapDurationSec,
    required this.activityType,
    required this.algorithm,
    required this.usesSelectedDistance,
    required this.startedAt,
    required this.receivedAt,
  });
  final Position position;
  final double proposedMeters;
  final bool breakRoute;
  final double gpsGapDurationSec;
  final double? speedDistanceMeters;
  final bool recoveringFromSteps;
  final DateTime? precedingStationaryFix;
  final DateTime? lastAcceptedCapture;
  final double rawGapDurationSec;
  final String activityType;
  final GpsSmoothingMode algorithm;
  final bool usesSelectedDistance;
  final DateTime? startedAt;
  final DateTime receivedAt;
}

typedef RecordGpsEnergyDescriptor = ({
  DateTime start,
  DateTime end,
  DateTime receivedAt,
  double meters,
  int ledgerGeneration,
  bool supported,
  bool continuousCapture,
});

typedef RecordGpsCreditResult = ({
  RecordGpsEnergyDescriptor? admittedEnergy,

  DateTime receivedAt,
  double distanceMeters,
  bool breakRoute,
});

abstract interface class RecordGpsCreditPort {
  RecordGpsCreditResult credit({
    required RecordGpsCreditRequest request,
    required AdaptiveDistanceLedger? ledger,
  });
}

/// No state publication, logging, or sensor subscriptions. Only the ledger
/// controls accepted intervals, their source epochs, and distance summation.
final class DefaultRecordGpsCredit implements RecordGpsCreditPort {
  const DefaultRecordGpsCredit();

  @override
  RecordGpsCreditResult credit({
    required RecordGpsCreditRequest request,
    required AdaptiveDistanceLedger? ledger,
  }) {
    var distance = request.proposedMeters;
    var breakRoute = request.breakRoute;
    final origin = request.startedAt;
    RecordGpsEnergyDescriptor? admittedEnergy;
    if (ledger != null && origin != null) {
      final previousCapture = request.lastAcceptedCapture;
      if (request.recoveringFromSteps) {
        ledger.updateSources(
          atUs: request.receivedAt.difference(origin).inMicroseconds,
          gpsAvailable: true,
          motionAvailable: false,
        );
      }
      final supported =
          distance == 0 ||
          request.precedingStationaryFix == null ||
          !request.precedingStationaryFix!.isAfter(
            previousCapture ?? request.position.timestamp,
          );
      final continuous = request.rawGapDurationSec == 0;
      final credited =
          !breakRoute &&
          request.gpsGapDurationSec == 0 &&
          (request.algorithm != GpsSmoothingMode.adaptiveIirSpeed ||
              request.speedDistanceMeters != null) &&
          previousCapture != null &&
          ledger.credit(
            DistanceSource.gps,
            startUs: previousCapture.difference(origin).inMicroseconds,
            endUs: request.position.timestamp.difference(origin).inMicroseconds,
            meters: distance,
            accuracyMeters: request.position.accuracy,
            continuousCapture: continuous,
            supported: supported,
            measuredSpeedMs:
                request.position.speedAccuracy.isFinite &&
                    request.position.speedAccuracy > 0 &&
                    request.position.speedAccuracy <=
                        KinematicLimits.forActivity(
                          request.activityType,
                        ).maxSpeedMs &&
                    request.position.speed.isFinite &&
                    request.position.speed >= 0
                ? request.position.speed
                : null,
            receivedAtUs: request.receivedAt.difference(origin).inMicroseconds,
          );
      if (credited) {
        admittedEnergy = (
          start: previousCapture,
          end: request.position.timestamp,
          receivedAt: request.receivedAt,
          meters: distance,
          ledgerGeneration: ledger.generation,
          supported: supported,
          continuousCapture: continuous,
        );
      }
      if (!credited) {
        distance = 0;
        if (request.usesSelectedDistance && request.proposedMeters > 0) {
          breakRoute = true;
        }
      }
    }
    return (
      admittedEnergy: admittedEnergy,
      receivedAt: request.receivedAt,
      distanceMeters: distance,
      breakRoute: breakRoute,
    );
  }
}
