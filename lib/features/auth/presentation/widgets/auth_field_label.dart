import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/widgets.dart';

class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    return Padding(
      padding: const EdgeInsets.only(left: 2.0, bottom: 6.0),
      child: Text(
        text,
        style: KineticTypography.label.copyWith(
          color: colors.textSecondary,
          fontSize: 13.0,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.05,
        ),
      ),
    );
  }
}
