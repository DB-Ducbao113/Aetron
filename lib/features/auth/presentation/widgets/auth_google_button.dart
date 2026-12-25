import 'package:fitness_exercise_application/shared/kinetic/kinetic.dart';
import 'package:fitness_exercise_application/shared/kinetic/native_liquid_glass.dart';
import 'package:flutter/widgets.dart';

class AuthGoogleMark extends StatelessWidget {
  const AuthGoogleMark({super.key, this.size = 20.0});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox.square(
          dimension: size,
          child: const CustomPaint(painter: _GoogleMarkPainter()),
        ),
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();

  static const Color _red = Color(0xFFEA4335);
  static const Color _blue = Color(0xFF4285F4);
  static const Color _yellow = Color(0xFFFBBC05);
  static const Color _green = Color(0xFF34A853);

  static final Path _redPath = Path()
    ..moveTo(24.0, 9.5)
    ..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
    ..lineTo(40.06, 6.25)
    ..cubicTo(35.9, 2.38, 30.47, 0.0, 24.0, 0.0)
    ..cubicTo(14.62, 0.0, 6.51, 5.38, 2.56, 13.22)
    ..lineTo(10.54, 19.41)
    ..cubicTo(12.43, 13.72, 17.74, 9.5, 24.0, 9.5)
    ..close();

  static final Path _bluePath = Path()
    ..moveTo(46.98, 24.55)
    ..cubicTo(46.98, 22.98, 46.83, 21.46, 46.6, 20.0)
    ..lineTo(24.0, 20.0)
    ..lineTo(24.0, 29.02)
    ..lineTo(36.94, 29.02)
    ..cubicTo(36.36, 31.98, 34.68, 34.5, 32.16, 36.2)
    ..lineTo(39.89, 42.2)
    ..cubicTo(44.4, 38.02, 46.98, 31.84, 46.98, 24.55)
    ..close();

  static final Path _yellowPath = Path()
    ..moveTo(10.53, 28.59)
    ..cubicTo(10.05, 27.14, 9.77, 25.6, 9.77, 24.0)
    ..cubicTo(9.77, 22.4, 10.04, 20.86, 10.53, 19.41)
    ..lineTo(2.55, 13.22)
    ..cubicTo(0.92, 16.46, 0.0, 20.12, 0.0, 24.0)
    ..cubicTo(0.0, 27.88, 0.92, 31.54, 2.56, 34.78)
    ..lineTo(10.53, 28.59)
    ..close();

  static final Path _greenPath = Path()
    ..moveTo(24.0, 48.0)
    ..cubicTo(30.48, 48.0, 35.93, 45.87, 39.89, 42.19)
    ..lineTo(32.16, 36.19)
    ..cubicTo(30.01, 37.64, 27.24, 38.49, 24.0, 38.49)
    ..cubicTo(17.74, 38.49, 12.43, 34.27, 10.53, 28.58)
    ..lineTo(2.55, 34.77)
    ..cubicTo(6.51, 42.62, 14.62, 48.0, 24.0, 48.0)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48.0, size.height / 48.0);
    final paint = Paint()..style = PaintingStyle.fill;
    paint.color = _red;
    canvas.drawPath(_redPath, paint);
    paint.color = _blue;
    canvas.drawPath(_bluePath, paint);
    paint.color = _yellow;
    canvas.drawPath(_yellowPath, paint);
    paint.color = _green;
    canvas.drawPath(_greenPath, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}

class AuthGoogleButton extends StatelessWidget {
  const AuthGoogleButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.disabled,
    required this.onPressed,
  });

  final String label;
  final bool isLoading;
  final bool disabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.kinetic;
    final enabled = !isLoading && !disabled;
    final highContrast =
        colors.highContrast || NativeLiquidGlass.increaseContrastOf(context);
    final borderColor = highContrast
        ? colors.borderControl
        : colors.borderStrong;
    final pillRadius = BorderRadius.circular(KineticTokens.radiusPill);
    final content = isLoading
        ? Center(
            child: KineticLoadingIndicator(
              color: colors.primary,
              width: 38.0,
              height: 6.0,
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const AuthGoogleMark(size: 19.0),
              const SizedBox(width: 10.0),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: KineticTypography.label.copyWith(
                    fontSize: 15.0,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                    letterSpacing: -0.1,
                  ),
                ),
              ),
            ],
          );

    final button = KineticPressable(
      onTap: enabled ? onPressed : null,
      haptic: true,
      pressedOpacity: 0.78,
      pressedScale: 0.98,
      minHeight: KineticTokens.buttonHeightHero,
      borderRadius: pillRadius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface2,
          borderRadius: pillRadius,
          border: Border.all(
            color: borderColor,
            width: highContrast ? 1.5 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          child: content,
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: enabled ? onPressed : null,
      child: enabled ? button : Opacity(opacity: 0.56, child: button),
    );
  }
}
