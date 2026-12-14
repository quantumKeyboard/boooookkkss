import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../tokens.dart';
import '../typography.dart';
import 'pressable.dart';

/// A shelf listed under a destination of the [SideNav].
final class SideNavShelf {
  const SideNavShelf({
    required this.name,
    required this.count,
    this.selected = false,
    this.onTap,
  });

  /// Display name; the caller disambiguates collisions ("Fiction / Classics").
  final String name;
  final int count;
  final bool selected;
  final VoidCallback? onTap;
}

/// A top-level destination of the [SideNav]; [shelves] (if any) are listed under it.
final class SideNavDestination {
  const SideNavDestination({
    required this.icon,
    required this.label,
    this.shelves = const [],
  });

  final IconData icon;
  final String label;
  final List<SideNavShelf> shelves;
}

/// The Windows sidebar (VISUAL_SPEC §3.12): fixed 248 dp wide, logo and wordmark, a search row, the
/// destinations with the library's shelves under them (this part scrolls), and Settings pinned to the
/// bottom. There is no collapsed rail: the width never changes.
class SideNav extends StatelessWidget {
  const SideNav({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.onSearch,
    required this.onSettings,
    this.settingsSelected = false,
    this.logo,
    this.searchHint = 'Ctrl K',
  });

  final List<SideNavDestination> destinations;

  /// The active destination (ignored while [settingsSelected]).
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;
  final VoidCallback onSettings;
  final bool settingsSelected;

  /// The logo tile, drawn 28 × 38. The app supplies its asset; null draws a plain stand-in.
  final Widget? logo;

  /// The keyboard shortcut shown at the right of the search row.
  final String searchHint;

  static const double width = 248;

  /// The scrolling part, flattened so long shelf lists build lazily.
  List<Widget> _entries() => [
    for (var i = 0; i < destinations.length; i++) ...[
      _Row(
        icon: destinations[i].icon,
        label: destinations[i].label,
        active: !settingsSelected && i == selectedIndex,
        onPressed: () => onSelected(i),
      ),
      if (destinations[i].shelves.isNotEmpty) ...[
        const _ShelvesHeading(),
        for (final shelf in destinations[i].shelves) _ShelfRow(shelf: shelf),
      ],
    ],
  ];

  @override
  Widget build(BuildContext context) {
    final entries = _entries();
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: BkColors.surface,
          border: Border(right: BorderSide(color: BkColors.line)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(BkSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Brand(logo: logo),
              const SizedBox(height: BkSpacing.s24),
              _SearchRow(hint: searchHint, onPressed: onSearch),
              const SizedBox(height: BkSpacing.s12),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: entries.length,
                  itemBuilder: (context, i) => entries[i],
                ),
              ),
              const SizedBox(height: BkSpacing.s8),
              _Row(
                icon: Icons.settings_outlined,
                label: 'Settings',
                active: settingsSelected,
                onPressed: onSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.logo});

  final Widget? logo;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 28,
            height: 38,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: logo ?? const ColoredBox(color: BkColors.tealDeep),
            ),
          ),
        ),
        const SizedBox(width: BkSpacing.s12),
        Flexible(
          child: Text(
            'boooookkkss',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BkText.wordmark.copyWith(color: BkColors.textHi),
          ),
        ),
      ],
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({required this.hint, required this.onPressed});

  final String hint;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: onPressed,
      semanticLabel: 'Search',
      minSize: const Size(0, 40),
      builder: (context, s) => ExcludeSemantics(
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
          decoration: BoxDecoration(
            color: BkColors.surface2,
            borderRadius: BorderRadius.circular(BkRadii.tile),
            border: s.focused
                ? Border.all(
                    color: BkColors.tealLight,
                    width: BkSizes.focusRing,
                  )
                : null,
          ),
          foregroundDecoration: s.pressed || s.hovered
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(BkRadii.tile),
                  color: BkColors.textHi.withValues(
                    alpha: s.pressed ? 0.08 : 0.04,
                  ),
                )
              : null,
          child: Row(
            children: [
              const Icon(Icons.search, size: 20, color: BkColors.textLo),
              const SizedBox(width: BkSpacing.s8),
              Expanded(
                child: Text(
                  'Search',
                  maxLines: 1,
                  style: BkText.bodySmall.copyWith(color: BkColors.textLo),
                ),
              ),
              Text(hint, style: BkText.label.copyWith(color: BkColors.textLo)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A destination row: 44 high, radius 12, icon 22 + label.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.active,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final color = active ? BkColors.tealLight : BkColors.textHi;
    return Semantics(
      selected: active,
      child: Pressable(
        onPressed: onPressed,
        semanticLabel: label,
        minSize: const Size(0, 44),
        builder: (context, s) => ExcludeSemantics(
          child: AnimatedContainer(
            duration: motionDuration(context, BkMotion.fast),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BkRadii.tile),
              color: active
                  ? BkColors.surface2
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
            child: Row(
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(width: BkSpacing.s12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.body.copyWith(
                      color: color,
                      fontWeight: FontWeight.w600,
                      fontVariations: const [FontVariation('wght', 600)],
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

class _ShelvesHeading extends StatelessWidget {
  const _ShelvesHeading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: 34,
        top: BkSpacing.s12,
        bottom: BkSpacing.s4,
      ),
      child: Text(
        'SHELVES',
        style: BkText.sectionCaps.copyWith(
          color: BkColors.textLo,
          fontSize: 12,
          height: 16 / 12,
        ),
      ),
    );
  }
}

class _ShelfRow extends StatelessWidget {
  const _ShelfRow({required this.shelf});

  final SideNavShelf shelf;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: shelf.selected,
      child: Pressable(
        onPressed: shelf.onTap,
        semanticLabel: '${shelf.name}, ${shelf.count} books',
        minSize: const Size(0, 36),
        builder: (context, s) => ExcludeSemantics(
          child: Container(
            height: 36,
            padding: const EdgeInsets.only(left: 34, right: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(BkRadii.tile),
              color: shelf.selected
                  ? BkColors.surface2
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
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    shelf.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.bodySmall.copyWith(
                      color: shelf.selected
                          ? BkColors.tealLight
                          : BkColors.textHi,
                    ),
                  ),
                ),
                const SizedBox(width: BkSpacing.s8),
                Text(
                  '${shelf.count}',
                  style: BkText.label.copyWith(color: BkColors.textLo),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
