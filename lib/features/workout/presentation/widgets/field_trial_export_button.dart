import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/core/providers/refresh_lane_providers.dart';
import 'package:fitness_exercise_application/core/services/refresh_owner_domain_lane.dart';
import 'package:fitness_exercise_application/features/workout/data/local/local_db.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_export.dart';
import 'package:fitness_exercise_application/features/workout/domain/repositories/workout_repository.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

typedef FieldExportShare = Future<void> Function(String path, Rect? origin);

final fieldExportShareProvider = Provider<FieldExportShare>(
  (ref) => (path, origin) async {
    await Share.shareXFiles(
      [XFile(path, mimeType: 'application/json')],
      text: 'Private Aetron field evaluation dataset',
      sharePositionOrigin: origin,
    );
  },
);

/// Export is repeatable from Summary or History Details, including offline.
class FieldTrialExportButton extends ConsumerStatefulWidget {
  const FieldTrialExportButton({super.key, required this.workoutId});
  final String workoutId;

  @override
  ConsumerState<FieldTrialExportButton> createState() =>
      _FieldTrialExportButtonState();
}

class _FieldTrialExportButtonState
    extends ConsumerState<FieldTrialExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    final owner = ref.read(currentUserIdProvider);
    final actionWorkoutId = widget.workoutId;
    if (owner == null) return;
    OperationStamp? stamp;
    OwnerDomainLane? lane;
    setState(() => _busy = true);
    try {
      final entered = await showDialog<String>(
        context: context,
        builder: (_) => const _ReferenceStepsDialog(),
      );
      if (!mounted || entered == null) return;
      if (ref.read(currentUserIdProvider) != owner ||
          widget.workoutId != actionWorkoutId) {
        return;
      }
      final view = ref.read(refreshDataViewSamplerProvider).sample(owner);
      if (view == null || view.ownerId != owner) return;
      final capturedLane = ref.read(refreshOwnerDomainLaneProvider);
      lane = capturedLane;
      final capturedStamp = capturedLane.beginRead(
        view,
        RefreshDomain.workouts,
      );
      stamp = capturedStamp;
      bool eligible(
        OperationStamp op, {
        required String featureOwner,
        required String workoutId,
      }) =>
          mounted &&
          ref.read(currentUserIdProvider) == owner &&
          featureOwner == owner &&
          workoutId == actionWorkoutId &&
          widget.workoutId == actionWorkoutId &&
          capturedLane is SharedOwnerDomainLane &&
          capturedLane.accepts(op, featureOwner, entityOwner: featureOwner) &&
          !capturedLane.isQuarantined(featureOwner, RefreshDomain.workouts) &&
          !LocalDB.isRecordingActive(workoutId);
      final repository = ref.read(workoutRepositoryProvider);
      final remote = ref.read(workoutRemoteDataSourceProvider);
      final share = ref.read(fieldExportShareProvider);
      final file = await exportFieldTrial(
        workoutId: actionWorkoutId,
        ownerId: owner,
        stamp: capturedStamp,
        readMetadata: repository.readEligibleFieldMetadata,
        isEligible: eligible,
        fetchRemote: () => remote.getFieldEvidence(actionWorkoutId, owner),
        referenceStepsAfter: int.tryParse(entered),
      );
      if (!mounted ||
          !eligible(
            capturedStamp,
            featureOwner: owner,
            workoutId: actionWorkoutId,
          )) {
        return;
      }
      final render = context.findRenderObject();
      final origin = render is RenderBox && render.hasSize
          ? render.localToGlobal(Offset.zero) & render.size
          : null;
      if (!mounted ||
          !eligible(
            capturedStamp,
            featureOwner: owner,
            workoutId: actionWorkoutId,
          )) {
        return;
      }
      await share(file.path, origin);
    } catch (error) {
      if (mounted &&
          !(error is FieldExportException &&
              error.state == FieldMetadataState.invalidated) &&
          stamp != null &&
          lane is SharedOwnerDomainLane &&
          ref.read(currentUserIdProvider) == owner &&
          widget.workoutId == actionWorkoutId &&
          lane.accepts(stamp, owner, entityOwner: owner) &&
          !lane.isQuarantined(owner, RefreshDomain.workouts) &&
          !LocalDB.isRecordingActive(actionWorkoutId)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Field export unavailable')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: _busy ? null : _export,
    icon: const Icon(Icons.download_outlined),
    label: Text(_busy ? 'Preparing private dataset…' : 'Export field results'),
  );
}

class _ReferenceStepsDialog extends StatefulWidget {
  const _ReferenceStepsDialog();

  @override
  State<_ReferenceStepsDialog> createState() => _ReferenceStepsDialogState();
}

class _ReferenceStepsDialogState extends State<_ReferenceStepsDialog> {
  final _steps = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _steps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Export field results'),
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Contains private GPS, sensor data and workout evidence. Save to a private location. Export again after synchronization for the latest backend snapshot.',
          ),
          TextFormField(
            controller: _steps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Counted reference steps (optional)',
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) return null;
              final n = int.tryParse(value.trim());
              return n == null || n < 0 ? 'Enter a non-negative integer' : null;
            },
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _steps.text.trim());
          }
        },
        child: const Text('Export JSON'),
      ),
    ],
  );
}
