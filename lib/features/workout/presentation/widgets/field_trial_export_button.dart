import 'package:fitness_exercise_application/core/providers/app_providers.dart';
import 'package:fitness_exercise_application/features/workout/data/local/field_trial_export.dart';
import 'package:fitness_exercise_application/features/workout/providers/workout_providers_infra.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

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
    if (owner == null) return;
    final remote = ref.read(workoutRemoteDataSourceProvider);
    setState(() => _busy = true);
    try {
      final entered = await showDialog<String>(
        context: context,
        builder: (_) => const _ReferenceStepsDialog(),
      );
      if (!mounted || entered == null) return;
      final file = await exportFieldTrial(
        workoutId: widget.workoutId,
        ownerId: owner,
        isCurrentOwner: () =>
            mounted && ref.read(currentUserIdProvider) == owner,
        fetchRemote: () => remote.getFieldEvidence(widget.workoutId, owner),
        referenceStepsAfter: int.tryParse(entered),
      );
      if (!mounted || ref.read(currentUserIdProvider) != owner) return;
      final render = context.findRenderObject();
      final origin = render is RenderBox && render.hasSize
          ? render.localToGlobal(Offset.zero) & render.size
          : null;
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        text: 'Private Aetron field evaluation dataset',
        sharePositionOrigin: origin,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Field export failed: $error')));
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
