import 'package:fitness_exercise_application/features/workout/domain/entities/structured_running_program.dart';
import 'package:fitness_exercise_application/shared/kinetic/blade_icons.dart';
import 'package:flutter/material.dart';

enum ProgramPhasePattern {
  diagonalBold,
  dots,
  solid,
  verticalLines,
  diagonalReverse,
}

@immutable
class ProgramPhaseStyle {
  const ProgramPhaseStyle({
    required this.stripFill,
    required this.stripBorder,
    required this.fgInk,
    required this.tintFill,
    required this.patternInk,
    required this.pattern,
    required this.icon,
    required this.labelVi,
    required this.labelEn,
  });

  final Color stripFill;
  final Color stripBorder;
  final Color fgInk;
  final Color tintFill;
  final Color patternInk;
  final ProgramPhasePattern pattern;
  final BladeIconName icon;
  final String labelVi;
  final String labelEn;

  String label({required bool isVi}) => isVi ? labelVi : labelEn;
}

abstract final class ProgramPhasePalette {
  static ProgramPhaseStyle of(ProgramPhaseType type, {required bool isDark}) =>
      switch (type) {
        ProgramPhaseType.sprint => _sprint(isDark),
        ProgramPhaseType.warmup => _warmup(isDark),
        ProgramPhaseType.run => _run(isDark, isTempo: false),
        ProgramPhaseType.tempo => _run(isDark, isTempo: true),
        ProgramPhaseType.walk => _walk(isDark),
        ProgramPhaseType.cooldown => _cooldown(isDark),
      };

  static ProgramPhaseStyle _sprint(bool isDark) => ProgramPhaseStyle(
    stripFill: isDark ? const Color(0xFF9E2806) : const Color(0xFF360A04),
    stripBorder: isDark ? const Color(0xFFFF9466) : const Color(0xFF360A04),
    fgInk: isDark ? const Color(0xFFFF9466) : const Color(0xFFA32600),
    tintFill: isDark ? const Color(0xFF3A211A) : const Color(0xFFFFF0EA),
    patternInk: const Color(0x6BFFFFFF),
    pattern: ProgramPhasePattern.diagonalBold,
    icon: BladeIconName.bolt,
    labelVi: 'Bứt tốc',
    labelEn: 'Sprint',
  );

  static ProgramPhaseStyle _warmup(bool isDark) => ProgramPhaseStyle(
    stripFill: isDark ? const Color(0xFF291A72) : const Color(0xFF3F2EA3),
    stripBorder: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF3F2EA3),
    fgInk: isDark ? const Color(0xFFC8B0FF) : const Color(0xFF5B21B6),
    tintFill: isDark ? const Color(0xFF281F44) : const Color(0xFFF3EEFF),
    patternInk: const Color(0x70FFFFFF),
    pattern: ProgramPhasePattern.dots,
    icon: BladeIconName.sunrise,
    labelVi: 'Khởi động',
    labelEn: 'Warm up',
  );

  static ProgramPhaseStyle _run(bool isDark, {required bool isTempo}) =>
      ProgramPhaseStyle(
        stripFill: isDark ? const Color(0xFF1E84FA) : const Color(0xFF0072E5),
        stripBorder: isDark ? const Color(0xFF1E84FA) : const Color(0xFF0072E5),
        fgInk: isDark ? const Color(0xFF8CC8FF) : const Color(0xFF0B57D0),
        tintFill: isDark ? const Color(0xFF162A42) : const Color(0xFFEAF3FF),
        patternInk: Colors.transparent,
        pattern: ProgramPhasePattern.solid,
        icon: isTempo ? BladeIconName.pulse : BladeIconName.run,
        labelVi: isTempo ? 'Nhịp độ' : 'Chạy',
        labelEn: isTempo ? 'Tempo' : 'Run',
      );

  static ProgramPhaseStyle _walk(bool isDark) => ProgramPhaseStyle(
    stripFill: isDark ? const Color(0xFF3EE084) : const Color(0xFF1AC766),
    stripBorder: isDark ? const Color(0xFF3EE084) : const Color(0xFF166534),
    fgInk: isDark ? const Color(0xFF63E69A) : const Color(0xFF166534),
    tintFill: isDark ? const Color(0xFF133022) : const Color(0xFFE8F8EE),
    patternInk: const Color(0x52082E18),
    pattern: ProgramPhasePattern.verticalLines,
    icon: BladeIconName.walk,
    labelVi: 'Đi bộ',
    labelEn: 'Walk',
  );

  static ProgramPhaseStyle _cooldown(bool isDark) => ProgramPhaseStyle(
    stripFill: isDark ? const Color(0xFFDCF7FF) : const Color(0xFFA2E4F7),
    stripBorder: isDark ? const Color(0xFFDCF7FF) : const Color(0xFF155E75),
    fgInk: isDark ? const Color(0xFF7CE0F4) : const Color(0xFF155E75),
    tintFill: isDark ? const Color(0xFF132E3B) : const Color(0xFFE6F5FA),
    patternInk: const Color(0x4D0E4455),
    pattern: ProgramPhasePattern.diagonalReverse,
    icon: BladeIconName.moon,
    labelVi: 'Thả lỏng',
    labelEn: 'Cool down',
  );
}

class ProgramPhasePatternPainter extends CustomPainter {
  const ProgramPhasePatternPainter({
    required this.pattern,
    required this.color,
  });

  final ProgramPhasePattern pattern;
  final Color color;

  void _paintDiagonal(Canvas canvas, Size size, {required bool reverse}) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = reverse ? 1.0 : 2.1;
    final step = reverse ? 6.0 : 5.5;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      final start = reverse ? Offset(x, size.height) : Offset(x, 0);
      final end = reverse
          ? Offset(x + size.height, 0)
          : Offset(x + size.height, size.height);
      canvas.drawLine(start, end, stroke);
    }
  }

  void _paintDots(Canvas canvas, Size size) {
    final fill = Paint()..color = color;
    const step = 5.0;
    for (var y = 2.5; y < size.height; y += step) {
      final offset = ((y / step).floor().isOdd) ? step * 0.5 : 0.0;
      for (var x = 2.0 + offset; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.1, fill);
      }
    }
  }

  void _paintVerticalLines(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (var x = 2.5; x < size.width; x += 4.5) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), stroke);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (pattern == ProgramPhasePattern.solid || size.isEmpty) {
      return;
    }
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    switch (pattern) {
      case ProgramPhasePattern.diagonalBold:
        _paintDiagonal(canvas, size, reverse: false);
      case ProgramPhasePattern.dots:
        _paintDots(canvas, size);
      case ProgramPhasePattern.verticalLines:
        _paintVerticalLines(canvas, size);
      case ProgramPhasePattern.diagonalReverse:
        _paintDiagonal(canvas, size, reverse: true);
      case ProgramPhasePattern.solid:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ProgramPhasePatternPainter oldDelegate) =>
      oldDelegate.pattern != pattern || oldDelegate.color != color;
}

class ProgramPhaseSwatch extends StatelessWidget {
  const ProgramPhaseSwatch({
    super.key,
    required this.style,
    this.width = 12,
    this.height = 10,
    this.radius = 3,
  });

  final ProgramPhaseStyle style;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return ExcludeSemantics(
      child: SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: borderRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: style.stripFill,
              borderRadius: borderRadius,
              border: Border.all(color: style.stripBorder, width: 1.0),
            ),
            child: CustomPaint(
              painter: ProgramPhasePatternPainter(
                pattern: style.pattern,
                color: style.patternInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
