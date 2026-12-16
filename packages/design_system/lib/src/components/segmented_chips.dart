import 'package:flutter/widgets.dart';

import '../tokens.dart';
import '../typography.dart';

/// A row of equal segments with one selected (Week / Month / Year). 48 dp hit area, a 40 dp pill with a `line`
/// border and a teal-tinted fill on the selected one. Each segment has the key `'$keyPrefix.${label(value)}'`.
class SegmentedChips<T> extends StatelessWidget {
  const SegmentedChips({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    this.keyPrefix = 'chips',
  });

  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(BkRadii.tile);
    return SizedBox(
      height: BkSizes.hitArea,
      child: Center(
        child: SizedBox(
          height: 40,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: BkColors.line),
            ),
            child: Row(
              children: [
                for (final v in values)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: v == selected,
                      label: label(v),
                      excludeSemantics: true,
                      onTap: () => onSelected(v),
                      child: GestureDetector(
                        key: Key('$keyPrefix.${label(v)}'),
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelected(v),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: radius,
                            color: v == selected
                                ? BkColors.teal.withValues(alpha: 0.18)
                                : null,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: BkSpacing.s8,
                              ),
                              child: Text(
                                label(v),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BkText.label.copyWith(
                                  color: v == selected
                                      ? BkColors.textHi
                                      : BkColors.textLo,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
