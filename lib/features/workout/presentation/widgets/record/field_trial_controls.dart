import 'package:fitness_exercise_application/features/workout/data/local/field_trial_journal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitness_exercise_application/features/iod/presentation/providers/iod_controller.dart';

/// Reference values are supplied by the observer, never inferred from Record.
class FieldTrialSetupDialog extends StatefulWidget {
  const FieldTrialSetupDialog({super.key, required this.activity});
  final String activity;

  @override
  State<FieldTrialSetupDialog> createState() => _FieldTrialSetupDialogState();
}

class _FieldTrialSetupDialogState extends State<FieldTrialSetupDialog> {
  final _form = GlobalKey<FormState>();
  final _trial = TextEditingController();
  final _route = TextEditingController();
  final _distance = TextEditingController();
  final _steps = TextEditingController();
  final _notes = TextEditingController();
  String _scenario = 'outdoor';

  @override
  void dispose() {
    for (final controller in [_trial, _route, _distance, _steps, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _optional(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Field trial · ${widget.activity}'),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _scenario,
              decoration: const InputDecoration(
                labelText: 'Observed trial scenario',
              ),
              items: const [
                DropdownMenuItem(value: 'outdoor', child: Text('Outdoor')),
                DropdownMenuItem(value: 'indoor', child: Text('Indoor')),
                DropdownMenuItem(value: 'mixed', child: Text('Mixed')),
                DropdownMenuItem(
                  value: 'stationary',
                  child: Text('Stationary'),
                ),
                DropdownMenuItem(
                  value: 'phone_shaking',
                  child: Text('Phone shaking'),
                ),
              ],
              onChanged: (value) => setState(() => _scenario = value!),
            ),
            TextFormField(
              controller: _trial,
              decoration: const InputDecoration(
                labelText: 'Trial ID (e.g. MW01)',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter trial ID' : null,
            ),
            TextFormField(
              controller: _route,
              decoration: const InputDecoration(
                labelText: 'Route ID (A / B / C)',
              ),
            ),
            TextFormField(
              controller: _distance,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Reference distance (m)',
              ),
              validator: (v) {
                final n = double.tryParse(v?.trim() ?? '');
                return n == null || !n.isFinite || n < 0
                    ? 'Enter measured distance ≥ 0'
                    : null;
              },
            ),
            TextFormField(
              controller: _steps,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Reference steps (optional)',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final n = int.tryParse(v.trim());
                return n == null || n < 0 ? 'Enter non-negative integer' : null;
              },
            ),
            TextFormField(
              controller: _notes,
              decoration: const InputDecoration(
                labelText: 'Reference method / phone placement',
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, const FieldTrialSetup()),
        child: const Text('Diagnostic only'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          Navigator.pop(
            context,
            FieldTrialSetup(
              trialId: _optional(_trial),
              routeId: _optional(_route),
              referenceMeters: double.parse(_distance.text.trim()),
              referenceSteps: int.tryParse(_steps.text.trim()),
              notes: _optional(_notes),
              scenario: _scenario,
            ),
          );
        },
        child: const Text('Start trial'),
      ),
    ],
  );
}

class FieldTrialControls extends ConsumerWidget {
  const FieldTrialControls({
    super.key,
    required this.environment,
    required this.source,
    required this.onIndoor,
    required this.onOutdoor,
    required this.lastMarker,
    required this.enabled,
  });

  final String environment;
  final String source;
  final VoidCallback onIndoor;
  final VoidCallback onOutdoor;
  final String? lastMarker;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prediction = ref.watch(
      iodControllerProvider.select(
        (s) => s.isRecording ? s.currentPrediction : null,
      ),
    );
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Record: $environment · $source',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            if (prediction != null)
              Text(
                'IOD: ${prediction.state.code} · ${(prediction.confidence * 100).round()}%',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            Text(
              'Ground truth: ${lastMarker ?? "not marked"}',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: enabled ? onIndoor : null,
                  child: const Text('Mark indoor'),
                ),
                OutlinedButton(
                  onPressed: enabled ? onOutdoor : null,
                  child: const Text('Mark outdoor'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
