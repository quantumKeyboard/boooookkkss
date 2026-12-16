import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';

/// One point of a [LineChart]: the axis [label] ('' for none), its [value] (null = no data, which breaks the line)
/// and the [tooltip] shown on hover or tap.
class LineChartPoint {
  const LineChartPoint({
    required this.label,
    required this.value,
    required this.tooltip,
  });

  final String label;
  final double? value;
  final String tooltip;
}

/// A trend line (VISUAL_SPEC §5.8): a teal gradient stroke (`tealLight` to `teal`) with a dot on every value, a `line` baseline and top
/// gridline, axis labels (every [labelEvery]th), and a tooltip line under the chart for the hovered or tapped point
/// ([caption] when none). A missing value leaves a gap; a lone value is a dot. Scales from zero to the largest
/// value, or to [maxValue]. All-empty points show [emptyText].
class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.points,
    this.height = 120,
    this.labelEvery = 1,
    this.maxValue,
    this.topLabel,
    this.caption = '',
    this.emptyText = 'Not enough data yet',
    this.semanticLabel = 'Line chart',
  });

  final List<LineChartPoint> points;
  final double height;
  final int labelEvery;
  final double? maxValue;
  final String? topLabel;
  final String caption;
  final String emptyText;
  final String semanticLabel;

  static const double labelHeight = 22;
  static const double dot = 3.5;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _picked;

  void _pick(int? i) {
    if (i == _picked) return;
    setState(() => _picked = i);
  }

  int? _indexAt(double dx, double width) {
    final n = widget.points.length;
    if (n == 0 || dx < 0 || dx > width) return null;
    return (dx / (width / n)).floor().clamp(0, n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.points;
    if (pts.every((p) => p.value == null)) {
      return Text(
        widget.emptyText,
        style: BkText.bodySmall.copyWith(color: BkColors.textLo),
      );
    }
    final picked = _picked != null && _picked! < pts.length ? _picked : null;
    final maxV =
        widget.maxValue ??
        pts.fold<double>(0, (m, p) => (p.value ?? 0) > m ? p.value! : m);
    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final width = c.maxWidth;
                return MouseRegion(
                  onHover: (e) => _pick(_indexAt(e.localPosition.dx, width)),
                  onExit: (_) => _pick(null),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) =>
                        _pick(_indexAt(d.localPosition.dx, width)),
                    child: CustomPaint(
                      size: Size(width, widget.height + LineChart.labelHeight),
                      painter: _LinePainter(
                        points: pts,
                        maxValue: maxV <= 0 ? 1 : maxV,
                        plotHeight: widget.height,
                        labelEvery: widget.labelEvery < 1
                            ? 1
                            : widget.labelEvery,
                        topLabel: widget.topLabel,
                        picked: picked,
                        labelStyle: BkText.label.copyWith(
                          color: BkColors.textLo,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: BkSpacing.s4),
            Text(
              picked == null
                  ? (widget.caption.isEmpty ? ' ' : widget.caption)
                  : pts[picked].tooltip,
              key: const Key('line.tooltip'),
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

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.points,
    required this.maxValue,
    required this.plotHeight,
    required this.labelEvery,
    required this.topLabel,
    required this.picked,
    required this.labelStyle,
  });

  final List<LineChartPoint> points;
  final double maxValue, plotHeight;
  final int labelEvery;
  final String? topLabel;
  final int? picked;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = BkColors.line
      ..strokeWidth = 1;
    final top = topLabel == null ? 6.0 : 14.0;
    final plot = plotHeight - top - 6; // a little room under the baseline dots
    final base = plotHeight - 6;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), grid);
    if (topLabel != null) {
      canvas.drawLine(Offset(0, top), Offset(size.width, top), grid);
      _text(canvas, topLabel!, const Offset(0, 0), size.width, left: true);
    }
    final slot = size.width / points.length;
    Offset at(int i) => Offset(
      slot * i + slot / 2,
      base - plot * ((points[i].value ?? 0) / maxValue).clamp(0.0, 1.0),
    );

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      // The brand gradient without its dark end, which would vanish on the page colour.
      ..shader = const LinearGradient(
        colors: [BkColors.tealLight, BkColors.teal],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    // One path per run of consecutive values.
    Path? run;
    for (var i = 0; i < points.length; i++) {
      if (points[i].value == null) {
        if (run != null) canvas.drawPath(run, stroke);
        run = null;
        continue;
      }
      final p = at(i);
      if (run == null) {
        run = Path()..moveTo(p.dx, p.dy);
      } else {
        run.lineTo(p.dx, p.dy);
      }
    }
    if (run != null) canvas.drawPath(run, stroke);

    final fill = Paint()..color = BkColors.tealLight;
    final ring = Paint()..color = BkColors.surface;
    for (var i = 0; i < points.length; i++) {
      if (points[i].value == null) continue;
      final p = at(i);
      final on = picked == i;
      canvas.drawCircle(p, LineChart.dot + (on ? 2.5 : 1.5), ring);
      canvas.drawCircle(p, LineChart.dot + (on ? 1 : 0), fill);
    }
    for (var i = 0; i < points.length; i += labelEvery) {
      if (points[i].label.isEmpty) continue;
      _text(
        canvas,
        points[i].label,
        Offset(slot * i + slot / 2, plotHeight + 4),
        slot * labelEvery,
        picked: picked == i,
      );
    }
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    double maxWidth, {
    bool left = false,
    bool picked = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: picked
            ? labelStyle.copyWith(color: BkColors.textHi)
            : labelStyle,
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth < 20 ? 20 : maxWidth);
    tp.paint(canvas, left ? at : Offset(at.dx - tp.width / 2, at.dy));
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points ||
      old.maxValue != maxValue ||
      old.picked != picked ||
      old.plotHeight != plotHeight ||
      old.topLabel != topLabel;
}
