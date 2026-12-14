import 'package:flutter/material.dart';

@immutable
class TrainingPlanPreviewSpec {
  final String id;
  final String titleVi;
  final String titleEn;
  final String badgeVi;
  final String badgeEn;
  final String metaVi;
  final String metaEn;
  final LinearGradient lightGradient;
  final LinearGradient darkGradient;
  final Color lightBorder;
  final Color darkBorder;
  final Color lightInk;
  final Color darkInk;
  final Color lightTitle;
  final Color darkTitle;

  const TrainingPlanPreviewSpec({
    required this.id,
    required this.titleVi,
    required this.titleEn,
    required this.badgeVi,
    required this.badgeEn,
    required this.metaVi,
    required this.metaEn,
    required this.lightGradient,
    required this.darkGradient,
    required this.lightBorder,
    required this.darkBorder,
    required this.lightInk,
    required this.darkInk,
    required this.lightTitle,
    required this.darkTitle,
  });

  String title(bool isVi) => isVi ? titleVi : titleEn;
  String badge(bool isVi) => isVi ? badgeVi : badgeEn;
  String meta(bool isVi) => isVi ? metaVi : metaEn;
  LinearGradient gradient(bool isDark) => isDark ? darkGradient : lightGradient;
  Color border(bool isDark) => isDark ? darkBorder : lightBorder;
  Color ink(bool isDark) => isDark ? darkInk : lightInk;
  Color titleColor(bool isDark) => isDark ? darkTitle : lightTitle;
}

const List<TrainingPlanPreviewSpec> kTrainingPlanPreviews = [
  TrainingPlanPreviewSpec(
    id: 'couch_to_5k',
    titleVi: 'Khởi đầu\n5K',
    titleEn: '5K\nStarter',
    badgeVi: '4 tuần · Người mới',
    badgeEn: '4 weeks · Beginner',
    metaVi: '3 buổi/tuần · 30 phút',
    metaEn: '3 days/wk · 30 min',
    lightGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFE0EEFD), Color(0xFFCBE2FB), Color(0xFFB3D6F8)],
    ),
    darkGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF1F3E61), Color(0xFF1A3656), Color(0xFF244973)],
    ),
    lightBorder: Color(0xFF9EC6F0),
    darkBorder: Color(0xFF4778AE),
    lightInk: Color(0xFF1E3A5F),
    darkInk: Color(0xFFC2DCF5),
    lightTitle: Color(0xFF0F243D),
    darkTitle: Color(0xFFF3F8FF),
  ),
  TrainingPlanPreviewSpec(
    id: 'easy_base_run',
    titleVi: 'Chạy\nthả lỏng',
    titleEn: 'Easy\nBase Run',
    badgeVi: 'Zone 2 · Phục hồi',
    badgeEn: 'Zone 2 · Recovery',
    metaVi: 'Nhịp nhẹ · 30–40 phút',
    metaEn: 'Easy pace · 30–40 min',
    lightGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFDCF4F0), Color(0xFFC0E8E2), Color(0xFFA0DBD7)],
    ),
    darkGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF19414A), Color(0xFF153841), Color(0xFF1F5756)],
    ),
    lightBorder: Color(0xFF88CBC4),
    darkBorder: Color(0xFF3E8E87),
    lightInk: Color(0xFF114A46),
    darkInk: Color(0xFFB3EFE7),
    lightTitle: Color(0xFF0A2E2B),
    darkTitle: Color(0xFFF1FCF9),
  ),
  TrainingPlanPreviewSpec(
    id: 'pace_builder_10k',
    titleVi: 'Xây tốc độ\n10K',
    titleEn: '10K Pace\nBuilder',
    badgeVi: '6 tuần · Tốc độ',
    badgeEn: '6 weeks · Speed',
    metaVi: '4 buổi/tuần · Tốc độ',
    metaEn: '4 days/wk · Tempo',
    lightGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF9EBE2), Color(0xFFF5DFD1), Color(0xFFF1D2C0)],
    ),
    darkGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF3A271F), Color(0xFF2F1F18), Color(0xFF4C3023)],
    ),
    lightBorder: Color(0xFFE4B99F),
    darkBorder: Color(0xFF9C694B),
    lightInk: Color(0xFF6B2810),
    darkInk: Color(0xFFF6CBB2),
    lightTitle: Color(0xFF3D1608),
    darkTitle: Color(0xFFFFF5EE),
  ),
  TrainingPlanPreviewSpec(
    id: 'speed_intervals',
    titleVi: 'Biến tốc\n5K',
    titleEn: '5K Speed\nIntervals',
    badgeVi: '4 tuần · Biến tốc',
    badgeEn: '4 weeks · Intervals',
    metaVi: '3 buổi/tuần · Biến tốc',
    metaEn: '3 days/wk · Intervals',
    lightGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFEDE9FB), Color(0xFFDFD7F8), Color(0xFFCEC3F5)],
    ),
    darkGradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF2D2242), Color(0xFF241B36), Color(0xFF3E2D5F)],
    ),
    lightBorder: Color(0xFFBAAAE9),
    darkBorder: Color(0xFF7B61B0),
    lightInk: Color(0xFF3F1D7A),
    darkInk: Color(0xFFDAC9FA),
    lightTitle: Color(0xFF24104A),
    darkTitle: Color(0xFFF7F4FF),
  ),
];
