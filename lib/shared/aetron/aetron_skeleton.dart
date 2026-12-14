import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton.dart';
import 'package:flutter/material.dart';

typedef AetronShimmer = KineticShimmerHost;
typedef AetronSkeletonBox = KineticSkeletonBox;
typedef AetronSkeletonCard = KineticSkeletonCard;

class HomeSkeletonView extends StatelessWidget {
  const HomeSkeletonView({super.key, this.shrinkWrap = false, this.physics});

  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) =>
      KineticSkeleton.home(shrinkWrap: shrinkWrap, physics: physics);
}

class AnalyticsSkeletonView extends StatelessWidget {
  const AnalyticsSkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.analytics();
}

class CalendarSkeletonView extends StatelessWidget {
  const CalendarSkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.calendar();
}

class ProfileSkeletonView extends StatelessWidget {
  const ProfileSkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.profile();
}

class ActivitySkeletonView extends StatelessWidget {
  const ActivitySkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.activity();
}

class WorkoutDetailsSkeletonView extends StatelessWidget {
  const WorkoutDetailsSkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.workoutDetails();
}

class SettingsSkeletonView extends StatelessWidget {
  const SettingsSkeletonView({super.key});

  @override
  Widget build(BuildContext context) => KineticSkeleton.settings();
}
