import 'package:fitness_exercise_application/shared/kinetic/kinetic_typography.dart';
import 'package:flutter/widgets.dart';

final RegExp _kNumericRunPattern = RegExp(r'[0-9]+(?:[.,:/][0-9]+)*');

List<InlineSpan> buildTabularTextSpans(
  String text, {
  required TextStyle baseStyle,
  required TargetPlatform platform,
}) {
  final matches = _kNumericRunPattern.allMatches(text);
  if (matches.isEmpty) {
    return <InlineSpan>[TextSpan(text: text, style: baseStyle)];
  }
  final numericStyle = KineticTypography.tabular(baseStyle, platform: platform);
  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in matches) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, match.start), style: baseStyle),
      );
    }
    spans.add(TextSpan(text: match.group(0), style: numericStyle));
    cursor = match.end;
  }
  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
  }
  return spans;
}

Widget buildTabularMixedText(
  String text, {
  required TextStyle baseStyle,
  required TargetPlatform platform,
  int? maxLines,
  bool softWrap = true,
  TextOverflow? overflow,
  TextAlign textAlign = TextAlign.start,
}) => Text.rich(
  TextSpan(
    children: buildTabularTextSpans(
      text,
      baseStyle: baseStyle,
      platform: platform,
    ),
  ),
  maxLines: maxLines,
  softWrap: softWrap,
  overflow: overflow,
  textAlign: textAlign,
);

class StandardSplitBarTickPainter extends CustomPainter {
  const StandardSplitBarTickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x38FFFFFF)
      ..strokeWidth = 1.0;
    for (var x = 8.0; x < size.width; x += 10.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant StandardSplitBarTickPainter oldDelegate) =>
      false;
}
