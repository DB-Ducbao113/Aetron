import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.isOffline = false,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final bool isOffline;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(KineticTokens.spaceXL),
      child: KineticStatePanel(
        title: title,
        message: message,
        tone: isOffline ? KineticStateTone.offline : KineticStateTone.error,
        onRetry: onRetry,
      ),
    ),
  );
}
