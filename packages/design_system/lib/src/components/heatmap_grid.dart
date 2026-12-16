import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';

/// One day of a [HeatmapGrid]: its [date], an intensity [level] 0 (none) to 4 (most) and the [tooltip] shown on
/// hover or tap ("Mar 4 · 52 min").
class HeatmapCell {
  const HeatmapCell({
    required this.date,
    required this.level,
    required this.tooltip,
  });

  final DateTime date;
  final int level;
  final String tooltip;
}

/// A yearly activity grid, GitHub style (VISUAL_SPEC §5.8): 12 x 12 cells, radius 3, 3 gap, 7 rows (Monday on
/// top), one column per week, month names above. Levels: 0 `line`, 1 `tealDeep`, 2 a mix of `tealDeep` and `teal`,
/// 3 `teal`, 4 `tealLight`.
///
/// [cells] run day by day and start on a Monday. The grid scrolls sideways and starts at the latest week. Hover or
/// tap a cell to read its tooltip under the grid.
class HeatmapGrid extends StatefulWidget {
  const HeatmapGrid({
    super.key,
    required this.cells,
    this.semanticLabel = 'Reading activity',
    this.onCellTap,
  });

  final List<HeatmapCell> cells;

  /// Called with the date of a tapped or clicked cell (the tooltip still shows). Optional: without it the grid
  /// behaves as before.
  final ValueChanged<DateTime>? onCellTap;
  final String semanticLabel;

  static const double cell = 12;
  static const double gap = 3;
  static const double radius = 3;
  static const double _labelHeight = 20;

  /// The fill of [level] (clamped to 0–4).
  static Color levelColor(int level) => switch (level.clamp(0, 4)) {
    0 => BkColors.line,
    1 => BkColors.tealDeep,
    2 => Color.lerp(BkColors.tealDeep, BkColors.teal, 0.5)!,
    3 => BkColors.teal,
    _ => BkColors.tealLight,
  };

  @override
  State<HeatmapGrid> createState() => _HeatmapGridState();
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
];

class _HeatmapGridState extends State<HeatmapGrid> {
  int? _picked;

  int get _weeks => (widget.cells.length + 6) ~/ 7;
  static const _step = HeatmapGrid.cell + HeatmapGrid.gap;

  int? _cellAt(Offset p) {
    if (p.dy < HeatmapGrid._labelHeight) return null;
    final col = (p.dx / _step).floor();
    final row = ((p.dy - HeatmapGrid._labelHeight) / _step).floor();
    if (col < 0 || row < 0 || row > 6) return null;
    final i = col * 7 + row;
    return i < widget.cells.length ? i : null;
  }

  /// Month names at the first week of each month, never closer than two weeks to the previous one.
  List<({int week, String name})> get _labels {
    final out = <({int week, String name})>[];
    for (var w = 0; w < _weeks; w++) {
      final d = widget.cells[w * 7].date;
      final prev = w == 0 ? null : widget.cells[(w - 1) * 7].date;
      if (prev != null && prev.month == d.month) continue;
      if (out.isNotEmpty && w - out.last.week < 3) out.removeLast();
      out.add((week: w, name: _months[d.month - 1]));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.cells.isEmpty) return const SizedBox.shrink();
    final width = _weeks * _step - HeatmapGrid.gap;
    final height = HeatmapGrid._labelHeight + 7 * _step - HeatmapGrid.gap;
    final picked = _picked;
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true, // starts at the latest week
              child: MouseRegion(
                onHover: (e) {
                  final i = _cellAt(e.localPosition);
                  if (i != _picked) setState(() => _picked = i);
                },
                onExit: (_) => setState(() => _picked = null),
                child: GestureDetector(
                  onTapDown: (d) {
                    final i = _cellAt(d.localPosition);
                    setState(() => _picked = i);
                    if (i != null) widget.onCellTap?.call(widget.cells[i].date);
                  },
                  child: CustomPaint(
                    size: Size(width, height),
                    painter: _GridPainter(
                      widget.cells,
                      _labels,
                      picked,
                      BkText.label.copyWith(color: BkColors.textLo),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: BkSpacing.s8),
            Text(
              picked == null ? ' ' : widget.cells[picked].tooltip,
              key: const Key('heatmap.tooltip'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: BkText.bodySmall.copyWith(color: BkColors.textLo),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.cells, this.labels, this.picked, this.labelStyle);

  final List<HeatmapCell> cells;
  final List<({int week, String name})> labels;
  final int? picked;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in labels) {
      final tp = TextPainter(
        text: TextSpan(text: l.name, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(l.week * (HeatmapGrid.cell + HeatmapGrid.gap), 0),
      );
    }
    final paint = Paint();
    for (var i = 0; i < cells.length; i++) {
      final x = (i ~/ 7) * (HeatmapGrid.cell + HeatmapGrid.gap);
      final y =
          HeatmapGrid._labelHeight +
          (i % 7) * (HeatmapGrid.cell + HeatmapGrid.gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, HeatmapGrid.cell, HeatmapGrid.cell),
        const Radius.circular(HeatmapGrid.radius),
      );
      paint.color = HeatmapGrid.levelColor(cells[i].level);
      canvas.drawRRect(rect, paint);
      if (i == picked) {
        canvas.drawRRect(
          rect.inflate(1),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = BkColors.textHi,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.cells != cells ||
      old.picked != picked ||
      old.labels.length != labels.length;
}
