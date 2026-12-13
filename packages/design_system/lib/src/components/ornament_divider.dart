import 'package:flutter/widgets.dart';

import '../tokens.dart';
import 'ornament_icons.dart';

/// line — tiny line icon — line. 1 dp `line` rules that flex, a 20 dp `textLo` ornament between them,
/// 12 dp gaps and 28 dp above and below (DESIGN §6.3).
class OrnamentDivider extends StatelessWidget {
  const OrnamentDivider({super.key, required this.icon});

  final OrnamentIcon icon;

  @override
  Widget build(BuildContext context) {
    const rule = Expanded(
      child: SizedBox(height: 1, child: ColoredBox(color: BkColors.line)),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: ExcludeSemantics(
        child: Row(
          children: [
            rule,
            const SizedBox(width: BkSpacing.s12),
            SizedBox(
              width: 20,
              height: 20,
              child: CustomPaint(painter: OrnamentIconPainter(icon)),
            ),
            const SizedBox(width: BkSpacing.s12),
            rule,
          ],
        ),
      ),
    );
  }
}
