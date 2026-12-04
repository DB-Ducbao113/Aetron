import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/core/constants/field_benchmark_config.dart';
import 'package:flutter/material.dart';

import '../../domain/models/indoor_outdoor_state.dart';
import 'iod_ground_truth_sheet.dart';

class WorkoutEnvironmentBadge extends StatelessWidget {
  const WorkoutEnvironmentBadge({
    super.key,
    required this.environmentHint,
    required this.isVi,
  });

  final String environmentHint;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final state = IndoorOutdoorState.fromCode(environmentHint);
    final label = state.localizedLabel(isVi);

    return FittedBox(
      alignment: AlignmentDirectional.centerStart,
      fit: BoxFit.scaleDown,
      child: KineticChip(
        label: label,
        icon: state.icon,
        isSelected: false,
        semanticLabel: '${isVi ? 'Môi trường' : 'Environment'}, $label',
        onTap: kIodGroundTruthControlsEnabled
            ? () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => IodGroundTruthSheet(isVi: isVi),
              )
            : null,
      ),
    );
  }
}
