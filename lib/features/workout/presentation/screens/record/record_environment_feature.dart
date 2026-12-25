import 'package:fitness_exercise_application/core/services/environment_detector.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_distance_ledger.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/adaptive/adaptive_source_arbiter.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/gps_smoothing_service.dart';
import 'package:fitness_exercise_application/features/workout/domain/services/record_speed_window.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_environment_controller.dart';
import 'package:fitness_exercise_application/features/workout/presentation/screens/record/workout_session_state.dart';

/// Independently testable environment-to-source projection.
/// This policy changes no canonical distance or GPS filter state.
final class RecordEnvironmentPolicy {
  const RecordEnvironmentPolicy();

  bool canConsumeIod({
    required WorkoutSessionState session,
    required IodState iod,
    required DateTime now,
  }) {
    if (session.status != RecordingState.active ||
        !const {
          'walking',
          'running',
          'cycling',
        }.contains(session.activityType.toLowerCase()) ||
        session.activityType.toLowerCase() == 'cycling' ||
        session.sessionId == null ||
        !iod.isRecording ||
        iod.sessionId != session.sessionId) {
      return false;
    }
    final snapshot = iod.latestSnapshot;
    final started = session.startedAt;
    if (snapshot == null ||
        started == null ||
        snapshot.timestamp.isBefore(started)) {
      return false;
    }
    final age = now.difference(snapshot.timestamp);
    return !age.isNegative && age <= WorkoutEnvironmentController.iodMaxAge;
  }

  String hint(ClassifierEvent event) => switch (event.environment) {
    TrackingEnvironment.outdoor => 'outdoor',
    TrackingEnvironment.indoor => 'indoor',
    TrackingEnvironment.detecting => 'detecting',
  };

  DistanceSource selectSource({
    required AdaptiveSourceArbiter arbiter,
    required WorkoutSessionState session,
    required DateTime now,
    required bool motionAvailable,
  }) => arbiter.resolve(
    now: now,
    environment: switch (session.sensorEnvironmentHint) {
      'indoor' => MeasurementEnvironment.indoor,
      'outdoor' => MeasurementEnvironment.outdoor,
      _ => MeasurementEnvironment.uncertain,
    },
    motionAvailable: motionAvailable,
    active: true,
  );

  WorkoutSessionState transition({
    required WorkoutSessionState session,
    required DistanceSource source,
  }) {
    final lane = switch (source) {
      DistanceSource.gps => 'gps',
      DistanceSource.motion => 'step_fallback',
      DistanceSource.unavailable => 'unavailable',
    };
    if (lane == session.recordingSource) return session;
    return session.copyWith(
      recordingSource: lane,
      gpsFallbackActive: source == DistanceSource.motion,
      trackingMode: source == DistanceSource.motion ? 'indoor' : 'outdoor',
      modeDecisionLocked: true,
      speedKmh: 0,
    );
  }
}

/// Stateful adapters are explicit callbacks, not hidden notifier mixin fields.
/// Only the parent notifier owns the actual session publication.
final class RecordEnvironmentFeature {
  RecordEnvironmentFeature({
    required WorkoutSessionState Function() readState,
    required void Function(WorkoutSessionState) publish,
    required DateTime Function() now,
    required bool Function() isMounted,
    required bool Function() motionAvailable,
    required AdaptiveSourceArbiter Function() arbiter,
    required RecordGpsFilterPort Function() gpsFilter,
    required WorkoutEnvironmentController controller,
    required void Function() requestGpsAnchorReset,
    required RecordSpeedWindow speedWindow,
    required void Function() refreshIndoorWatchdog,
    void Function()? clearMotionObservations,
    RecordEnvironmentPolicy policy = const RecordEnvironmentPolicy(),
  }) : _readState = readState,
       _publish = publish,
       _now = now,
       _isMounted = isMounted,
       _motionAvailable = motionAvailable,
       _arbiter = arbiter,
       _gpsFilter = gpsFilter,
       _controller = controller,
       _requestGpsAnchorReset = requestGpsAnchorReset,
       _speedWindow = speedWindow,
       _refreshIndoorWatchdog = refreshIndoorWatchdog,
       _clearMotionObservations = clearMotionObservations,
       _policy = policy;

  final WorkoutSessionState Function() _readState;
  final void Function(WorkoutSessionState) _publish;
  final DateTime Function() _now;
  final bool Function() _isMounted;
  final bool Function() _motionAvailable;
  final AdaptiveSourceArbiter Function() _arbiter;
  final RecordGpsFilterPort Function() _gpsFilter;
  final WorkoutEnvironmentController _controller;
  final void Function() _requestGpsAnchorReset;
  final RecordSpeedWindow _speedWindow;
  final void Function() _refreshIndoorWatchdog;
  final void Function()? _clearMotionObservations;

  void beforeLaneChange() {
    // Source ownership changes do not interrupt the active sensor timeline.
    if (_readState().status != RecordingState.active) {
      _clearMotionObservations?.call();
    }
  }

  final RecordEnvironmentPolicy _policy;

  void ingestIod(IodState iod) {
    if (!_isMounted()) return;
    final current = _readState();
    if (!_policy.canConsumeIod(session: current, iod: iod, now: _now())) return;
    _controller.addSensorSnapshot(iod.latestSnapshot!, now: _now());
  }

  void onClassifierEvent(ClassifierEvent event) {
    if (!_isMounted()) return;
    final current = _readState();
    if (current.status != RecordingState.active ||
        current.activityType.toLowerCase() == 'cycling') {
      return;
    }
    _publish(current.copyWith(environmentHint: _policy.hint(event)));
    reconcile();
  }

  void reconcile() {
    final current = _readState();
    if (!const {
          'walking',
          'running',
          'cycling',
        }.contains(current.activityType.toLowerCase()) ||
        current.status != RecordingState.active) {
      return;
    }
    final source = _policy.selectSource(
      arbiter: _arbiter(),
      session: current,
      now: _now(),
      motionAvailable: _motionAvailable(),
    );
    final confirmed = _arbiter().confirmsOutdoorTravel(_now());
    final next = _policy.transition(session: current, source: source);
    if (identical(current, next)) {
      if (confirmed != current.gpsTravelConfirmed) {
        _publish(current.copyWith(gpsTravelConfirmed: confirmed));
      }
      return;
    }
    _requestGpsAnchorReset();
    _gpsFilter().reset();
    _speedWindow.clear();
    _publish(next.copyWith(gpsTravelConfirmed: confirmed));
    _refreshIndoorWatchdog();
  }
}
