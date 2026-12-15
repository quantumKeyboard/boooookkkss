import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';

/// The entry to mark as current: the last one whose target is at or before [position].
int? currentTocEntry(List<OutlineItem> items, Anchor position) {
  int? current;
  for (final (i, item) in items.indexed) {
    if (item.target.compareTo(position) <= 0) current = i;
  }
  return current;
}

/// The table of contents in the reader theme: levels indented, the current entry marked.
class TocSheet extends StatelessWidget {
  const TocSheet({
    super.key,
    required this.items,
    required this.position,
    required this.theme,
    required this.onSelected,
  });

  final List<OutlineItem> items;
  final Anchor position;
  final ReaderTheme theme;
  final ValueChanged<OutlineItem> onSelected;

  @override
  Widget build(BuildContext context) {
    final current = currentTocEntry(items, position);
    return BottomSheetSurface(
      color: theme.surface,
      padding: const EdgeInsets.fromLTRB(0, BkSpacing.s24, 0, BkSpacing.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
            child: Text(
              'Contents',
              style: BkText.title.copyWith(color: theme.text),
            ),
          ),
          const SizedBox(height: BkSpacing.s12),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(BkSpacing.s24),
              child: Text(
                'This book has no table of contents.',
                style: BkText.body.copyWith(color: theme.dim),
              ),
            )
          else
            Flexible(
              child: ListView.builder(
                key: const Key('toc.list'),
                shrinkWrap: true,
                // Opens with the current entry near the top.
                controller: ScrollController(
                  initialScrollOffset:
                      ((current ?? 0) - 2).clamp(0, 1 << 20) * 48.0,
                ),
                itemExtent: 48,
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  final isCurrent = i == current;
                  return Semantics(
                    button: true,
                    selected: isCurrent,
                    child: GestureDetector(
                      key: Key('toc.$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelected(item),
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: BkSpacing.s24 + item.level * BkSpacing.s16,
                          right: BkSpacing.s24,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: BkText.body.copyWith(
                                  color: isCurrent ? theme.text : theme.dim,
                                  fontWeight: isCurrent
                                      ? FontWeight.w700
                                      : null,
                                ),
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                key: const Key('toc.current'),
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: theme.text,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows [child] as a modal reader sheet: at most 640 wide and 80 % of the screen tall.
///
/// A sheet opened from a screen inside the shell passes [aboveShell] so it covers the pill and the tab bar; on the
/// shell's own navigator they would be drawn over its lower edge and take the taps meant for its buttons.
Future<T?> showReaderSheet<T>(
  BuildContext context,
  ReaderTheme theme,
  Widget child, {
  bool aboveShell = false,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: aboveShell,
  isScrollControlled: true,
  // The sheet paints its own rounded surface.
  backgroundColor: theme.surface.withValues(alpha: 0),
  barrierColor: BottomSheetSurface.scrim,
  constraints: BoxConstraints(
    maxWidth: 640,
    maxHeight: MediaQuery.sizeOf(context).height * 0.8,
  ),
  builder: (context) => child,
);
