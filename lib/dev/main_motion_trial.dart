// Developer-only entry point. No auth, workout repository, sync or database.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

import '../core/services/sensor/native_step_sensor_adapter.dart';
import '../core/services/step_tracking_service.dart';
import '../features/iod/data/datasources/iod_sensor_acquisition_service.dart';
import '../features/iod/data/repositories/iod_experiment_storage.dart';
import '../features/workout/domain/services/step_motion_gate.dart';
import 'motion_trial_replay.dart';

void main() {
  if (!kDebugMode || !const bool.fromEnvironment('AETRON_MOTION_TRIAL')) {
    throw UnsupportedError(
      'Motion trials require debug mode and AETRON_MOTION_TRIAL=true',
    );
  }
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: MotionTrialScreen()));
}

class MotionTrialScreen extends StatefulWidget {
  const MotionTrialScreen({super.key});
  @override
  State<MotionTrialScreen> createState() => _MotionTrialScreenState();
}

class _MotionTrialScreenState extends State<MotionTrialScreen> {
  final trial = TextEditingController();
  final height = TextEditingController();
  final countedSteps = TextEditingController();
  final note = TextEditingController();
  String activity = 'walking', gender = 'unspecified';
  String? activeTrialId;
  String status = 'Enter a trial ID. Keep the app in the foreground.';
  final storage = IodExperimentStorage();
  IodSensorAcquisitionService? acquisition;
  StepTrackingService? steps;
  final subscriptions = <StreamSubscription<dynamic>>[];
  Timer? timer;
  IOSink? sink;
  File? file;
  MotionTrialReplay? replay;
  Map<String, Object?>? latest;
  bool recording = false, busy = false;
  int sequence = 0, startedUs = 0;
  int? stoppedUs;
  Object? writeError;

  void emit(String type, Map<String, Object?> data) {
    if (sink == null || writeError != null) return;
    final event = <String, dynamic>{
      'type': type,
      'seq': sequence++,
      'receipt_us': DateTime.now().toUtc().microsecondsSinceEpoch,
      ...data,
    };
    try {
      sink!.writeln(jsonEncode(event));
      if (replay != null && type != 'header') {
        final output = replay!.add(event);
        if (['native_update', 'tick', 'stop'].contains(type)) {
          latest = output;
          sink!.writeln(
            jsonEncode({
              'type': 'policy_output',
              'input_seq': event['seq'],
              'policies': output,
            }),
          );
        }
      }
    } catch (error) {
      writeError = error;
      if (mounted) setState(() => status = 'Recording failed: $error');
    }
  }

  Future<void> start() async {
    setState(() => busy = true);
    try {
      final profileHeight = height.text.isEmpty
          ? null
          : double.parse(height.text);
      if (profileHeight != null &&
          (!profileHeight.isFinite || profileHeight <= 0)) {
        throw ArgumentError('Height must be positive');
      }
      // Validate the ID before requesting hardware or creating an output.
      if (!RegExp(r'^[A-Za-z0-9_-]{1,80}$').hasMatch(trial.text)) {
        throw ArgumentError('Trial ID: 1–80 letters, digits, _ or -');
      }
      final permission = Platform.isIOS
          ? Permission.sensors
          : Permission.activityRecognition;
      final granted = await permission.request();
      if (!granted.isGranted && !granted.isLimited) {
        throw StateError('Motion permission was declined');
      }
      var gpsPermission = await Geolocator.checkPermission();
      if (gpsPermission == LocationPermission.denied) {
        gpsPermission = await Geolocator.requestPermission();
      }
      await sink?.flush();
      await sink?.close();
      file = await storage.createMotionTrialFile(trial.text);
      activeTrialId = trial.text;
      countedSteps.clear();
      sink = file!.openWrite();
      writeError = null;
      unawaited(
        sink!.done.catchError((Object error) {
          writeError = error;
          if (mounted) setState(() => status = 'File write failed: $error');
        }),
      );
      sequence = 0;
      startedUs = DateTime.now().toUtc().microsecondsSinceEpoch;
      stoppedUs = null;
      final policy = ExperimentalMotionPolicy(
        minAccelerationMeanMs2: .35,
        quietGyroVarianceRad2S2: 1,
        quietMagneticVarianceUt2: 1,
      );
      final header = <String, dynamic>{
        'schema': 'aetron_motion_trial_v1',
        'build_commit': const String.fromEnvironment(
          'AETRON_BUILD_COMMIT',
          defaultValue: 'unspecified',
        ),
        'refinement': 'detrended_local_peak_v2',
        'trial_id': trial.text,
        'started_at_us': startedUs,
        'activity': activity,
        'height_cm': profileHeight,
        'gender': gender,
        'platform': Platform.operatingSystem,
        'os_version': Platform.operatingSystemVersion,
        'experimental_policy': policy.toJson(),
        'native_activity_recognition': 'unavailable_in_current_runtime',
        'distance_ownership': 'controlled_step_fallback',
        'gps_role': 'recorded_context_only',
        'acceleration': 'gravity_compensated_m_s2',
        'rotation': 'rad_s',
        'magnetic_field': 'microtesla',
        'timestamp_unit': 'utc_microseconds',
        'platform_report_schema':
            'verbatim_native_payload_timestampMs_is_utc_milliseconds',
      };
      replay = null;
      emit('header', header);
      replay = MotionTrialReplay(header);
      recording = true;
      acquisition = IodSensorAcquisitionService();
      subscriptions.add(
        acquisition!.motionVectorStream.listen((s) {
          if (recording) {
            emit('imu', {
              'kind': s.kind.name,
              'capture_us': s.timestamp.toUtc().microsecondsSinceEpoch,
              'x': s.x,
              'y': s.y,
              'z': s.z,
            });
          }
        }),
      );
      acquisition!.startWorkoutMotion();
      final adapter = NativeStepSensorAdapter();
      final nativeStatus = await adapter.checkStatus();
      emit('sensor_status', {
        'available': nativeStatus.isAvailable,
        'has_permission': nativeStatus.hasPermission,
        'native_distance_available': nativeStatus.isDistanceAvailable,
        'message': nativeStatus.message,
      });
      steps = StepTrackingService(adapter: adapter);
      subscriptions.add(
        adapter.nativeReportStream.listen((report) {
          if (recording) {
            emit('native_report', {
              'native_receipt_us': report.receivedAt.microsecondsSinceEpoch,
              'platform_report': report.report,
            });
          }
        }),
      );
      subscriptions.add(
        adapter.sampleStream.listen(
          (s) {
            if (recording) {
              emit('raw_native', {
                'raw_cumulative_steps': s.rawSteps,
                'session_cumulative_distance_m': s.nativeDistanceMeters,
                'capture_us': s.capturedAt?.toUtc().microsecondsSinceEpoch,
                'timestamp_us': s.timestamp.toUtc().microsecondsSinceEpoch,
                'native_receipt_us': s.receivedTimestamp
                    ?.toUtc()
                    .microsecondsSinceEpoch,
                'cadence_steps_s': s.nativeCadenceStepsPerSec,
                'source': s.source.name,
              });
            }
          },
          onError: (Object error) =>
              emit('sensor_error', {'sensor': 'native', 'error': '$error'}),
        ),
      );
      subscriptions.add(
        steps!.updateStream.listen((u) {
          if (recording) {
            emit('native_update', {
              'total_steps': u.totalSessionSteps,
              'active_steps': u.activeSessionSteps,
              'delta_steps': u.deltaSteps,
              'cadence_spm': u.currentCadenceSpm,
              'average_cadence_spm': u.avgCadenceSpm,
              'cadence_available': u.isCadenceAvailable,
              'timestamp_us': u.timestamp.toUtc().microsecondsSinceEpoch,
              'capture_us': u.capturedAt?.toUtc().microsecondsSinceEpoch,
              'paused': u.isPaused,
              'source': u.source.name,
              'distance_delta_m': u.nativeDistanceDeltaMeters,
              'distance_start_us': u.nativeDistanceStartedAt
                  ?.toUtc()
                  .microsecondsSinceEpoch,
            });
          }
        }),
      );
      await steps!.startTracking(activityType: activity);
      if (gpsPermission == LocationPermission.always ||
          gpsPermission == LocationPermission.whileInUse) {
        subscriptions.add(
          Geolocator.getPositionStream().listen(
            (p) {
              if (recording) {
                emit('gps', {
                  'capture_us': p.timestamp.toUtc().microsecondsSinceEpoch,
                  'latitude': p.latitude,
                  'longitude': p.longitude,
                  'accuracy_m': p.accuracy,
                  'altitude_m': p.altitude,
                  'speed_m_s': p.speed,
                  'speed_accuracy_m_s': p.speedAccuracy,
                  'heading_degrees': p.heading,
                  'is_mocked': p.isMocked,
                });
              }
            },
            onError: (Object error) =>
                emit('sensor_error', {'sensor': 'gps', 'error': '$error'}),
          ),
        );
      } else {
        emit('sensor_status', {
          'sensor': 'gps',
          'available': false,
          'reason': 'location_permission_not_granted',
        });
      }
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        emit('tick', {});
        unawaited(flush());
        if (mounted) setState(() {});
      });
      setState(() => status = 'Recording ${file!.path}');
    } catch (error) {
      emit('sensor_error', {'error': '$error'});
      await stop();
      setState(() => status = 'Trial could not start: $error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> flush() async {
    try {
      await sink?.flush();
    } catch (error) {
      writeError = error;
      if (mounted) setState(() => status = 'File write failed: $error');
    }
  }

  Future<void> stop() async {
    recording = false;
    timer?.cancel();
    for (final sub in subscriptions) {
      await sub.cancel();
    }
    subscriptions.clear();
    steps?.dispose();
    steps = null;
    acquisition?.dispose();
    acquisition = null;
    if (stoppedUs == null && sink != null) {
      stoppedUs = DateTime.now().toUtc().microsecondsSinceEpoch;
      emit('stop', {'capture_us': stoppedUs});
      await flush();
    }
    if (mounted) {
      setState(
        () => status = writeError == null
            ? 'Stopped. Add manual reference counts, then export.'
            : 'File write failed: $writeError',
      );
    }
  }

  void annotate() {
    final count = int.tryParse(countedSteps.text);
    if (count == null || count < 0) {
      setState(
        () => status = 'Enter a nonnegative manually counted step total',
      );
      return;
    }
    emit('annotation', {
      'trial_id': activeTrialId,
      'window_start_us': startedUs,
      'window_end_us':
          stoppedUs ?? DateTime.now().toUtc().microsecondsSinceEpoch,
      'manual_cumulative_steps': count,
      'note': note.text,
      'reference': 'manual_observer',
      'independent_from_policy': true,
    });
    unawaited(flush());
    setState(() => status = 'Manual reference saved: $count steps');
  }

  Future<void> export() async {
    setState(() => busy = true);
    try {
      await stop();
      await flush();
      if (file != null && writeError == null) {
        await Share.shareXFiles([
          XFile(file!.path),
        ], text: 'Aetron motion trial $activeTrialId');
      }
    } catch (error) {
      if (mounted) setState(() => status = 'Export failed: $error');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stopTrial() async {
    setState(() => busy = true);
    try {
      await stop();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    recording = false;
    timer?.cancel();
    for (final sub in subscriptions) {
      unawaited(sub.cancel());
    }
    steps?.dispose();
    acquisition?.dispose();
    unawaited(sink?.close());
    trial.dispose();
    height.dispose();
    countedSteps.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Motion trial · developer only')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Unvalidated experimental policy. No workout data is saved. '
            'All three policies receive identical observations. GPS is recorded context.',
          ),
          TextField(
            controller: trial,
            enabled: !recording && !busy,
            decoration: const InputDecoration(labelText: 'Trial ID'),
          ),
          DropdownButton<String>(
            value: activity,
            isExpanded: true,
            items: [
              for (final v in ['walking', 'running'])
                DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: recording || busy
                ? null
                : (v) => setState(() => activity = v!),
          ),
          TextField(
            controller: height,
            enabled: !recording && !busy,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Measured height (cm), optional',
            ),
          ),
          DropdownButton<String>(
            value: gender,
            isExpanded: true,
            items: [
              for (final v in ['unspecified', 'male', 'female'])
                DropdownMenuItem(value: v, child: Text(v)),
            ],
            onChanged: recording || busy
                ? null
                : (v) => setState(() => gender = v!),
          ),
          Wrap(
            spacing: 12,
            children: [
              FilledButton(
                onPressed: recording || busy ? null : start,
                child: const Text('Start trial'),
              ),
              FilledButton(
                onPressed: recording && !busy ? stopTrial : null,
                child: const Text('Stop trial'),
              ),
            ],
          ),
          TextField(
            controller: countedSteps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Manually counted cumulative steps',
            ),
          ),
          TextField(
            controller: note,
            decoration: const InputDecoration(
              labelText:
                  'Observer / placement / scene / reference distance / notes',
            ),
          ),
          FilledButton(
            onPressed: sink == null || busy ? null : annotate,
            child: const Text('Save manual annotation'),
          ),
          OutlinedButton(
            onPressed: sink == null || busy ? null : export,
            child: const Text('Stop and export JSONL'),
          ),
          SelectableText(status),
          if (latest != null)
            SelectableText(const JsonEncoder.withIndent('  ').convert(latest)),
        ],
      ),
    ),
  );
}
