import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' hide Rect;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'annotation_providers.dart';
import 'selection.dart';
import 'selection_layer.dart';

/// What the toolbar asks of the reader.
typedef ToolbarActions = ({
  void Function(ReaderSelection sel, Annotation? existing, HighlightColor color)
  color,
  void Function(ReaderSelection sel, Annotation? existing) note,
  void Function(ReaderSelection sel) copy,
  void Function(ReaderSelection sel) lookup,
  void Function(Annotation existing) delete,
});

/// The selection toolbar: five colour dots · Note · Copy (· Look up for one word) (· Delete for an existing highlight). It floats above the
/// selection (below it when there is no room) and follows it when the pages move ([repaint]).
class SelectionToolbar extends ConsumerStatefulWidget {
  const SelectionToolbar({
    super.key,
    required this.bookId,
    required this.pages,
    required this.theme,
    required this.repaint,
    required this.actions,
    this.hidden = false,
  });

  final String bookId;
  final PageRegistry pages;
  final ReaderTheme theme;
  final Listenable repaint;
  final ToolbarActions actions;

  /// True while a dictionary popup is open for the selected word: the word's meaning is the only thing on screen then.
  final bool hidden;

  @override
  ConsumerState<SelectionToolbar> createState() => _SelectionToolbarState();
}

class _SelectionToolbarState extends ConsumerState<SelectionToolbar> {
  @override
  void initState() {
    super.initState();
    widget.repaint.addListener(_moved);
  }

  @override
  void didUpdateWidget(SelectionToolbar old) {
    super.didUpdateWidget(old);
    if (!identical(old.repaint, widget.repaint)) {
      old.repaint.removeListener(_moved);
      widget.repaint.addListener(_moved);
    }
  }

  @override
  void dispose() {
    widget.repaint.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final sel = ref.watch(readerSelectionProvider(widget.bookId));
    if (sel == null || widget.hidden) return const SizedBox.shrink();
    Annotation? existing;
    final id = sel.annotationId;
    if (id != null) {
      final list =
          ref
              .watch(
                chapterAnnotationsProvider((
                  bookId: widget.bookId,
                  chapter: sel.start.chapter,
                )),
              )
              .value ??
          const <Annotation>[];
      for (final a in list) {
        if (a.id == id) existing = a;
      }
    }
    final boxes = widget.pages.globalBoxes(sel.start, sel.end);
    final me = context.findRenderObject();
    if (boxes.isEmpty || me is! RenderBox || !me.hasSize) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _moved());
      return const SizedBox.expand();
    }
    var bounds = boxes.first;
    for (final b in boxes) {
      bounds = bounds.expandToInclude(b);
    }
    final local = Rect.fromPoints(
      me.globalToLocal(bounds.topLeft),
      me.globalToLocal(bounds.bottomRight),
    );
    final theme = widget.theme;
    final a = widget.actions;
    Widget dot(String colorId) {
      final color = HighlightColor.values.firstWhere((c) => c.name == colorId);
      final chosen = existing != null && existing.color == color;
      return Semantics(
        button: true,
        label: 'Highlight $colorId',
        child: GestureDetector(
          key: Key('toolbar.color.$colorId'),
          behavior: HitTestBehavior.opaque,
          onTap: () => a.color(sel, existing, color),
          child: SizedBox(
            width: 36,
            height: 44,
            child: Center(
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: ReaderHighlights.swatch(theme, colorId),
                  shape: BoxShape.circle,
                  border: chosen
                      ? Border.all(color: theme.text, width: 2)
                      : null,
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget action(String key, String label, VoidCallback onTap) =>
        GestureDetector(
          key: Key(key),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BkSpacing.s12,
              vertical: BkSpacing.s12,
            ),
            child: Text(label, style: BkText.label.copyWith(color: theme.text)),
          ),
        );

    final bar = Container(
      key: const Key('selection.toolbar'),
      padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s8),
      decoration: BoxDecoration(
        color: theme.surface,
        borderRadius: BorderRadius.circular(BkRadii.tile),
        border: Border.all(color: theme.text.withValues(alpha: 0.12)),
      ),
      child: _withNote(
        existing?.note,
        theme,
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final id in ReaderHighlights.ids) dot(id),
            const SizedBox(width: BkSpacing.s4),
            action(
              'toolbar.note',
              existing?.note == null ? 'Note' : 'Edit note',
              () => a.note(sel, existing),
            ),
            action('toolbar.copy', 'Copy', () => a.copy(sel)),
            if (widget.pages.singleWord(sel.start, sel.end) != null)
              action('toolbar.lookup', 'Look up', () => a.lookup(sel)),
            if (existing != null)
              action('toolbar.delete', 'Delete', () => a.delete(existing!)),
          ],
        ),
      ),
    );
    return CustomSingleChildLayout(
      delegate: _ToolbarLayout(
        local,
        below: sel.touch ? SelectionHandles.size : 0,
      ),
      child: bar,
    );
  }
}

/// [bar] with [note]'s text above it (an existing note shows what it says).
Widget _withNote(String? note, ReaderTheme theme, Widget bar) {
  if (note == null) return bar;
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(
          BkSpacing.s8,
          BkSpacing.s12,
          BkSpacing.s8,
          0,
        ),
        child: Text(
          note,
          key: const Key('toolbar.noteText'),
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: BkText.bodySmall.copyWith(color: theme.text),
        ),
      ),
      bar,
    ],
  );
}

/// Above [target] when there is room, else below it (past the handles); clamped inside the view.
class _ToolbarLayout extends SingleChildLayoutDelegate {
  _ToolbarLayout(this.target, {required this.below});

  final Rect target;
  final double below;
  static const gap = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) => BoxConstraints(
    maxWidth: (c.maxWidth - 2 * gap).clamp(0, double.infinity),
    maxHeight: c.maxHeight,
  );

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = (target.center.dx - child.width / 2).clamp(
      gap,
      (size.width - child.width - gap).clamp(gap, double.infinity),
    );
    final above = target.top - child.height - gap;
    final y = above >= gap
        ? above
        : (target.bottom + below + gap).clamp(
            gap,
            (size.height - child.height - gap).clamp(gap, double.infinity),
          );
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_ToolbarLayout old) =>
      old.target != target || old.below != below;
}
