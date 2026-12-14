import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../tokens.dart';
import '../typography.dart';
import 'pressable.dart';

/// One tab of the [FloatingTabBar].
final class TabItem {
  const TabItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// The Android bottom navigation: a floating 64 dp pill of equal tabs, and the round search button to
/// its right (VISUAL_SPEC §3.11). Includes the 16 dp side insets and the 12 dp gap; the shell adds the
/// 12 dp above the bottom safe area. At 412 dp the bar is 304 wide.
class FloatingTabBar extends StatelessWidget {
  const FloatingTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSearch,
  }) : assert(items.length >= 2);

  final List<TabItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;

  static const double height = 64;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s16),
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: BkColors.surface2,
                  borderRadius: BorderRadius.circular(BkRadii.button),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      Expanded(
                        child: _Tab(
                          item: items[i],
                          selected: i == selectedIndex,
                          onPressed: () => onSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: BkSpacing.s12),
            _SearchButton(onPressed: onSearch),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.onPressed,
  });

  final TabItem item;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = selected ? BkColors.tealLight : BkColors.textLo;
    return Semantics(
      selected: selected,
      child: Pressable(
        onPressed: onPressed,
        semanticLabel: item.label,
        minSize: const Size(0, FloatingTabBar.height),
        builder: (context, s) => ExcludeSemantics(
          child: AnimatedContainer(
            duration: motionDuration(context, BkMotion.fast),
            curve: BkMotion.curve,
            width: 56,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BkRadii.button),
              color: selected
                  ? BkColors.tealDeep
                  : (s.pressed
                        ? BkColors.textHi.withValues(alpha: 0.08)
                        : (s.hovered
                              ? BkColors.textHi.withValues(alpha: 0.06)
                              : null)),
              border: s.focused
                  ? Border.all(
                      color: BkColors.tealLight,
                      width: BkSizes.focusRing,
                    )
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, size: 24, color: color),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  softWrap: false,
                  style: BkText.label.copyWith(
                    color: color,
                    fontSize: 11,
                    height: 14 / 11,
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

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Search',
      minSize: Size.zero,
      builder: (context, s) => ExcludeSemantics(
        child: Container(
          width: FloatingTabBar.height,
          height: FloatingTabBar.height,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: BkColors.surface2,
            border: s.focused
                ? Border.all(
                    color: BkColors.tealLight,
                    width: BkSizes.focusRing,
                  )
                : null,
          ),
          foregroundDecoration: s.pressed
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  color: BkColors.textHi.withValues(alpha: 0.08),
                )
              : null,
          child: const Icon(Icons.search, size: 24, color: BkColors.textHi),
        ),
      ),
    );
  }
}
