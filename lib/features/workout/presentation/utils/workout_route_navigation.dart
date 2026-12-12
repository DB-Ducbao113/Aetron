import 'package:flutter/material.dart';

void popCurrentWorkoutRoute(BuildContext context, bool mounted) {
  if (!mounted) {
    return;
  }
  final navigator = Navigator.of(context);
  final isCurrent = ModalRoute.of(context)?.isCurrent ?? false;
  if (navigator.mounted && isCurrent && navigator.canPop()) {
    navigator.pop();
  }
}
