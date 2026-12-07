import 'package:isar/isar.dart';

part 'local_gps_point.g.dart';

@collection
class LocalGPSPoint {
  Id id = Isar.autoIncrement;

  @Index()
  late String sessionId;

  // Deprecated: was always 0. Use sessionId for joining to LocalWorkout.
  int localWorkoutId = 0;

  late DateTime timestamp;
  // Device receipt time, independent of capture and server ingestion time.
  // Nullable for records written before this capture contract.
  DateTime? receivedAt;
  late double latitude;
  late double longitude;
  double? altitude;
  double? speed;
  double? accuracy;
  double? heading;
  double? headingAccuracy;
  double? speedAccuracy;
  double? altitudeAccuracy;
  bool? isMocked;
  String? deviceSource;
  late String confidence;

  bool isSynced = false;
}
