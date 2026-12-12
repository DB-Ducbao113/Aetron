import 'package:fitness_exercise_application/features/profile/presentation/screens/athlete_name_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/screens/profile_setup_screen.dart';
import 'package:fitness_exercise_application/features/profile/presentation/widgets/setup/profile_setup_helpers.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:flutter/material.dart';

export 'athlete_name_screen.dart';

class AthleteSetupFlow extends StatefulWidget {
  const AthleteSetupFlow({super.key});

  @override
  State<AthleteSetupFlow> createState() => _AthleteSetupFlowState();
}

class _AthleteSetupFlowState extends State<AthleteSetupFlow> {
  bool? _hasDisplayName;

  @override
  void initState() {
    super.initState();
    final initialName = extractInitialDisplayName(readSafeSetupUser());
    _hasDisplayName = initialName.isNotEmpty;
  }

  void _handleNameCompleted() {
    if (!mounted) {
      return;
    }
    setState(() => _hasDisplayName = true);
  }

  @override
  Widget build(BuildContext context) {
    final hasName = _hasDisplayName;
    if (hasName == null) {
      final colors = context.kinetic;
      return Scaffold(
        backgroundColor: colors.background,
        body: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: KineticGlasslineBackdrop(isDark: colors.isDark),
                ),
              ),
            ),
            Center(
              child: KineticGlassSurface(
                borderRadius: KineticTokens.radiusXL,
                padding: const EdgeInsets.all(KineticTokens.spaceLG),
                shadows: colors.isDark
                    ? KineticTokens.shadowCardDark()
                    : KineticTokens.shadowCardLight(),
                child: KineticActivitySpinner(color: colors.primary, size: 28),
              ),
            ),
          ],
        ),
      );
    }
    if (hasName) {
      return const ProfileSetupScreen(hideDisplayNameField: true);
    }
    return AthleteNameScreen(onComplete: _handleNameCompleted);
  }
}
