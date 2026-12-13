import 'package:flutter/widgets.dart';

import '../gradients.dart';

/// The bookmark ribbon on an in-progress cover: 22 × 34, a swallow-tail notch 8 deep at the bottom, the
/// vertical brand gradient. [CoverCard] places it 10 dp from the cover's right edge, flush to the top.
class Ribbon extends StatelessWidget {
  const Ribbon({super.key});

  static const double width = 22;
  static const double height = 34;
  static const double notch = 8;

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _RibbonPainter()),
    ),
  );
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - Ribbon.notch)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = BkGradients.brandVertical.createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => false;
}
