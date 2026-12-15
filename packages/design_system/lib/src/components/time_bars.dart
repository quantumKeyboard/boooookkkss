import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';
import 'gradient_progress_bar.dart';

/// One bar of [TimeBars]: its [label], the [value] text and the [fraction] (0–1) of the longest.
class TimeBarRow {
  const TimeBarRow({
    required this.label,
    required this.value,
    required this.fraction,
  });

  final String label;
  final String value;
  final double fraction;
}

/// Horizontal bars (VISUAL_SPEC §5.8): the label and its value on one line, the brand-gradient bar on a `line`
/// track under it. [emptyText] shows when there are no rows.
class TimeBars extends StatelessWidget {
  const TimeBars({
    super.key,
    required this.rows,
    this.emptyText = 'Nothing read yet',
  });

  final List<TimeBarRow> rows;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Text(
        emptyText,
        style: BkText.bodySmall.copyWith(color: BkColors.textLo),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: BkSpacing.s12),
          Semantics(
            container: true,
            label: '${rows[i].label}, ${rows[i].value}',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BkText.bodySmall.copyWith(
                            color: BkColors.textHi,
                          ),
                        ),
                      ),
                      const SizedBox(width: BkSpacing.s12),
                      Text(
                        rows[i].value,
                        maxLines: 1,
                        style: BkText.label.copyWith(color: BkColors.textLo),
                      ),
                    ],
                  ),
                  const SizedBox(height: BkSpacing.s4),
                  GradientProgressBar(
                    value: rows[i].fraction,
                    semanticLabel: rows[i].label,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
