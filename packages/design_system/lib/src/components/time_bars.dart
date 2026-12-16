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
    this.onTap,
  });

  /// Makes the whole row a button (a book's stats page).
  final VoidCallback? onTap;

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
          _Tappable(
            onTap: rows[i].onTap,
            child: Semantics(
              container: true,
              label: '${rows[i].label}, ${rows[i].value}',
              onTap: rows[i].onTap,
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
          ),
        ],
      ],
    );
  }
}

/// Wraps a row in a click target when it has an [onTap]; otherwise the row as it is.
class _Tappable extends StatelessWidget {
  const _Tappable({required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}
