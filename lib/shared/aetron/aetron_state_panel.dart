import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

enum AetronStateTone { error, offline }

class AetronStatePanel extends StatelessWidget {
  const AetronStatePanel({
    super.key,
    required this.title,
    required this.message,
    required this.tone,
    this.retryLabel,
    this.onRetry,
  });

  final String title;
  final String message;
  final AetronStateTone tone;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => KineticStatePanel(
    title: title,
    message: message,
    tone: tone == AetronStateTone.offline
        ? KineticStateTone.offline
        : KineticStateTone.error,
    retryLabel: retryLabel,
    onRetry: onRetry,
  );
}

class AetronOfflineBanner extends StatelessWidget {
  const AetronOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) => const KineticOfflineBanner();
}
