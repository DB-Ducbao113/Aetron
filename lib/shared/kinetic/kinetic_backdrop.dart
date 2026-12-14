import 'package:fitness_exercise_application/shared/kinetic/kinetic_colors.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_gradients.dart';
import 'package:flutter/material.dart';

class SceneBackdrop extends StatelessWidget {
  final Color tint;

  const SceneBackdrop({super.key, required this.tint});

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: KineticGradients.sceneWash(colors, tint),
      ),
      child: const SizedBox.expand(),
    );
  }
}
