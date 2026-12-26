import 'package:fitness_exercise_application/shared/kinetic/kinetic_shimmer_host.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_detail_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_flow_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_primitives.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_secondary_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_skeleton_views.dart';
import 'package:fitness_exercise_application/shared/kinetic/kinetic_tokens.dart';
import 'package:flutter/material.dart';

export 'kinetic_shimmer_host.dart';
export 'kinetic_skeleton_detail_views.dart';
export 'kinetic_skeleton_flow_views.dart';
export 'kinetic_skeleton_primitives.dart';
export 'kinetic_skeleton_secondary_views.dart';
export 'kinetic_skeleton_views.dart';

class KineticSkeleton {
  const KineticSkeleton._();

  static const Duration shimmerDuration = KineticShimmerHost.defaultDuration;

  static Widget box({
    double? width,
    double? height,
    double borderRadius = KineticTokens.radiusSM,
    EdgeInsetsGeometry? margin,
    Color? color,
  }) => KineticSkeletonBox(
    width: width,
    height: height,
    borderRadius: borderRadius,
    margin: margin,
    color: color,
  );

  static Widget card({
    Widget? child,
    double? width,
    double? height,
    EdgeInsetsGeometry padding = const EdgeInsets.all(KineticTokens.spaceMD),
    double borderRadius = KineticTokens.radiusCard,
    EdgeInsetsGeometry? margin,
    Color? color,
    Color? borderColor,
  }) => KineticSkeletonCard(
    width: width,
    height: height,
    padding: padding,
    borderRadius: borderRadius,
    margin: margin,
    color: color,
    borderColor: borderColor,
    child: child,
  );

  static Widget circle({
    double size = 48,
    EdgeInsetsGeometry? margin,
    Color? color,
  }) => KineticSkeletonCircle(size: size, margin: margin, color: color);

  static Widget home({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticHomeSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget analytics({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticAnalyticsSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget calendar({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticCalendarSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget profile({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticProfileSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget activity({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticActivitySkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget workoutDetails({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticWorkoutDetailsSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget settings({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
  }) => KineticSettingsSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
  );

  static Widget achievements({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
    String? semanticsLabel,
    double? topPadding,
  }) => KineticAchievementsSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
    semanticsLabel: semanticsLabel,
    topPadding: topPadding,
  );

  static Widget goal({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
    String? semanticsLabel,
    double? topPadding,
    double? bottomPadding,
  }) => KineticGoalSkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
    semanticsLabel: semanticsLabel,
    topPadding: topPadding,
    bottomPadding: bottomPadding,
  );

  static Widget summary({
    bool shrinkWrap = false,
    ScrollPhysics? physics,
    bool? isVi,
    String? semanticsLabel,
    double? topPadding,
  }) => KineticWorkoutSummarySkeletonView(
    shrinkWrap: shrinkWrap,
    physics: physics,
    isVi: isVi,
    semanticsLabel: semanticsLabel,
    topPadding: topPadding,
  );

  static Widget welcome({bool? isVi, String? semanticsLabel}) =>
      KineticWelcomeSkeletonView(isVi: isVi, semanticsLabel: semanticsLabel);

  static Widget setupFlow({bool? isVi, String? semanticsLabel}) =>
      KineticSetupFlowSkeletonView(isVi: isVi, semanticsLabel: semanticsLabel);
}
