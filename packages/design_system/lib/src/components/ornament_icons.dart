import 'package:flutter/widgets.dart';

import '../tokens.dart';

/// The four ornament icons of [OrnamentDivider] (original designs, simple strokes).
enum OrnamentIcon { spectacles, openBook, quill, bookmark }

/// Draws an [OrnamentIcon] in a 20 × 20 box: round caps and joins, [strokeWidth] 1.5, [color] `textLo`.
class OrnamentIconPainter extends CustomPainter {
  const OrnamentIconPainter(
    this.icon, {
    this.color = BkColors.textLo,
    this.strokeWidth = 1.5,
  });

  final OrnamentIcon icon;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 20, size.height / 20);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (icon) {
      case OrnamentIcon.spectacles:
        canvas.drawCircle(const Offset(5.6, 11.2), 4, p);
        canvas.drawCircle(const Offset(14.4, 11.2), 4, p);
        canvas.drawPath(
          Path()
            ..moveTo(9.5, 10.2)
            ..quadraticBezierTo(10, 8.8, 10.5, 10.2),
          p,
        );
        canvas.drawLine(const Offset(1.8, 9.6), const Offset(0.8, 7.2), p);
        canvas.drawLine(const Offset(18.2, 9.6), const Offset(19.2, 7.2), p);
      case OrnamentIcon.openBook:
        canvas.drawPath(
          Path()
            ..moveTo(10, 6)
            ..cubicTo(8, 4.4, 4.6, 4, 1.6, 4.6)
            ..lineTo(1.6, 15.2)
            ..cubicTo(4.6, 14.6, 8, 15, 10, 16.6)
            ..cubicTo(12, 15, 15.4, 14.6, 18.4, 15.2)
            ..lineTo(18.4, 4.6)
            ..cubicTo(15.4, 4, 12, 4.4, 10, 6)
            ..lineTo(10, 16.6),
          p,
        );
      case OrnamentIcon.quill:
        canvas.drawPath(
          Path()
            ..moveTo(16.8, 2.4)
            ..cubicTo(10.4, 2.8, 6.2, 7.6, 5.6, 13.6)
            ..cubicTo(9.4, 13.2, 14.4, 10, 16.8, 2.4)
            ..close(),
          p,
        );
        canvas.drawLine(const Offset(5.6, 13.6), const Offset(2.6, 17.6), p);
        canvas.drawLine(const Offset(4.6, 15.2), const Offset(12.6, 7.4), p);
      case OrnamentIcon.bookmark:
        canvas.drawPath(
          Path()
            ..moveTo(5, 2.6)
            ..lineTo(15, 2.6)
            ..lineTo(15, 17.4)
            ..lineTo(10, 13.4)
            ..lineTo(5, 17.4)
            ..close(),
          p,
        );
    }
  }

  @override
  bool shouldRepaint(OrnamentIconPainter old) =>
      old.icon != icon || old.color != color || old.strokeWidth != strokeWidth;
}
