import 'package:flutter/widgets.dart';

import '../gradients.dart';
import '../tokens.dart';
import '../typography.dart';

/// One bar of a [BarChart]: the axis [label] ('' for none), its [value] and the [tooltip] shown on hover or tap
/// ("Tue 9 Dec · 42 min").
class BarChartBar {
  const BarChartBar({
    required this.label,
    required this.value,
    required this.tooltip,
  });

  final String label;
  final double value;
  final String tooltip;
}

/// Vertical bars on a baseline (VISUAL_SPEC §5.8): the brand gradient from the top of each bar to the bottom,
/// a `line` baseline and top gridline, axis labels under the bars (every [labelEvery]th), and a tooltip line
/// under the chart for the hovered or tapped bar ([caption] when none). Bars scale to the largest value, or to
/// [maxValue]; [topLabel] names the top gridline ("1 h"). An empty or all-zero list shows [emptyText].
class BarChart extends StatefulWidget {
  const BarChart({
    super.key,
    required this.bars,
    this.height = 140,
    this.labelEvery = 1,
    this.maxValue,
    this.topLabel,
    this.caption = '',
    this.emptyText = 'Nothing read yet',
    this.semanticLabel = 'Bar chart',
    this.onSelected,
  });

  final List<BarChartBar> bars;

  /// The plot height; labels and the tooltip line come on top of it.
  final double height;
  final int labelEvery;
  final double? maxValue;
  final String? topLabel;
  final String caption;
  final String emptyText;
  final String semanticLabel;

  /// Called with the index of a tapped bar (null when it is cleared).
  final ValueChanged<int?>? onSelected;

  static const double labelHeight = 22;
  static const double minBar = 3;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _picked;

  void _pick(int? i) {
    if (i == _picked) return;
    setState(() => _picked = i);
  }

  int? _indexAt(double dx, double width) {
    final n = widget.bars.length;
    if (n == 0 || dx < 0 || dx > width) return null;
    return (dx / (width / n)).floor().clamp(0, n - 1);
  }

  @override
  Widget build(BuildContext context) {
    final bars = widget.bars;
    final empty = bars.isEmpty || bars.every((b) => b.value <= 0);
    if (empty) {
      return Text(
        widget.emptyText,
        style: BkText.bodySmall.copyWith(color: BkColors.textLo),
      );
    }
    final picked = _picked != null && _picked! < bars.length ? _picked : null;
    final maxV =
        widget.maxValue ??
        bars.fold<double>(0, (m, b) => b.value > m ? b.value : m);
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
                    onTapDown: (d) {
                      final i = _indexAt(d.localPosition.dx, width);
                      _pick(i);
                      widget.onSelected?.call(i);
                    },
                    child: CustomPaint(
                      size: Size(width, widget.height + BarChart.labelHeight),
                      painter: _BarPainter(
                        bars: bars,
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
                  : bars[picked].tooltip,
              key: const Key('bars.tooltip'),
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

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.bars,
    required this.maxValue,
    required this.plotHeight,
    required this.labelEvery,
    required this.topLabel,
    required this.picked,
    required this.labelStyle,
  });

  final List<BarChartBar> bars;
  final double maxValue, plotHeight;
  final int labelEvery;
  final String? topLabel;
  final int? picked;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = BkColors.line
      ..strokeWidth = 1;
    final top = topLabel == null
        ? 0.0
        : 14.0; // room for the label above the plot
    final plot = plotHeight - top;
    final base = plotHeight;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), line);
    if (topLabel != null) {
      canvas.drawLine(Offset(0, top), Offset(size.width, top), line);
      _text(canvas, topLabel!, Offset(0, 0), size.width, left: true);
    }
    final slot = size.width / bars.length;
    final barW = (slot * 0.62).clamp(2.0, 28.0);
    final shader = BkGradients.brandVertical.createShader(
      Rect.fromLTWH(0, top, size.width, plot),
    );
    for (var i = 0; i < bars.length; i++) {
      final v = bars[i].value;
      final h = v <= 0
          ? 0.0
          : (plot * (v / maxValue)).clamp(BarChart.minBar, plot);
      final cx = slot * i + slot / 2;
      final dim = picked != null && picked != i;
      if (h == 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - barW / 2, base - 2, barW, 2),
            const Radius.circular(1),
          ),
          Paint()..color = BkColors.line,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(cx - barW / 2, base - h, barW, h),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()
            ..shader = shader
            // The bars next to the picked one fade towards the page colour.
            ..colorFilter = dim
                ? ColorFilter.mode(
                    BkColors.ink.withValues(alpha: 0.55),
                    BlendMode.srcOver,
                  )
                : null,
        );
      }
      if (i % labelEvery == 0 && bars[i].label.isNotEmpty) {
        _text(
          canvas,
          bars[i].label,
          Offset(cx, base + 4),
          slot * labelEvery,
          picked: picked == i,
        );
      }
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
  bool shouldRepaint(_BarPainter old) =>
      old.bars != bars ||
      old.maxValue != maxValue ||
      old.picked != picked ||
      old.plotHeight != plotHeight ||
      old.topLabel != topLabel;
}
