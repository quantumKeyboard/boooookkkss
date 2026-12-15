import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:material_ui/material_ui.dart';

import 'location.dart';

/// Which annotations the list shows.
enum AnnotationFilter { all, highlights, notes, bookmarks }

extension on AnnotationFilter {
  String get label => switch (this) {
    AnnotationFilter.all => 'All',
    AnnotationFilter.highlights => 'Highlights',
    AnnotationFilter.notes => 'Notes',
    AnnotationFilter.bookmarks => 'Bookmarks',
  };

  bool accepts(Annotation a) => switch (this) {
    AnnotationFilter.all => true,
    AnnotationFilter.highlights => a.kind == AnnotationKind.highlight,
    AnnotationFilter.notes => a.kind == AnnotationKind.note,
    AnnotationFilter.bookmarks => a.kind == AnnotationKind.bookmark,
  };
}

/// The app chrome's colours as a [ReaderTheme], for showing reader sheets outside the reader (book detail).
const chromeSheetTheme = ReaderTheme(
  id: 'chrome',
  name: 'Chrome',
  background: BkColors.ink,
  text: BkColors.textHi,
  headerBand: BkColors.ink,
  accent: BkColors.teal,
  surface: BkColors.surface,
  isDark: true,
);

/// The book's highlights, notes and bookmarks in reading order, filtered by chips; a tap picks one. [footer]
/// (export, auto-sync) sits under the list.
class AnnotationsSheet extends StatefulWidget {
  const AnnotationsSheet({
    super.key,
    required this.theme,
    required this.annotations,
    required this.outline,
    required this.fixedLayout,
    required this.onSelected,
    this.orphaned = const {},
    this.initialFilter = AnnotationFilter.all,
    this.footer,
    this.onDelete,
    this.onDeleteAll,
    this.undoBanner,
  });

  final ReaderTheme theme;
  final List<Annotation> annotations;
  final List<OutlineItem> outline;
  final bool fixedLayout;
  final ValueChanged<Annotation> onSelected;

  /// Annotations whose text was not found in the book (kept, shown as such).
  final Set<String> orphaned;
  final AnnotationFilter initialFilter;
  final Widget? footer;

  /// Shows a trash button on every row (T724); the host deletes with an undo window.
  final ValueChanged<Annotation>? onDelete;

  /// Shows "Delete all" under the list; the host asks first.
  final VoidCallback? onDeleteAll;

  /// An `UndoBanner` for the last delete, shown under the list while its window is open.
  final Widget? undoBanner;

  @override
  State<AnnotationsSheet> createState() => _AnnotationsSheetState();
}

class _AnnotationsSheetState extends State<AnnotationsSheet> {
  late var _filter = widget.initialFilter;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final shown = widget.annotations.where(_filter.accepts).toList();
    return BottomSheetSurface(
      color: theme.surface,
      padding: EdgeInsets.fromLTRB(
        0,
        BkSpacing.s24,
        0,
        BkSpacing.s8 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
            child: Row(
              children: [
                for (final f in AnnotationFilter.values)
                  Padding(
                    padding: const EdgeInsets.only(right: BkSpacing.s8),
                    child: _Chip(
                      key: Key('ann.filter.${f.name}'),
                      label: f.label,
                      selected: f == _filter,
                      theme: theme,
                      onTap: () => setState(() => _filter = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: BkSpacing.s12),
          Flexible(
            child: shown.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(BkSpacing.s24),
                    child: Text(
                      'Nothing here yet. Select text to highlight it.',
                      key: const Key('ann.empty'),
                      textAlign: TextAlign.center,
                      style: BkText.bodySmall.copyWith(color: theme.dim),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: BkSpacing.s24,
                    ),
                    itemCount: shown.length,
                    itemBuilder: (context, i) => _Row(
                      annotation: shown[i],
                      theme: theme,
                      location: locationLabel(
                        widget.outline,
                        shown[i].range.start,
                        fixedLayout: widget.fixedLayout,
                      ),
                      orphaned: widget.orphaned.contains(shown[i].id),
                      onTap: () => widget.onSelected(shown[i]),
                      onDelete: widget.onDelete == null
                          ? null
                          : () => widget.onDelete!(shown[i]),
                    ),
                  ),
          ),
          if (widget.undoBanner case final banner?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BkSpacing.s24,
                BkSpacing.s8,
                BkSpacing.s24,
                0,
              ),
              child: banner,
            ),
          if (widget.onDeleteAll != null && widget.annotations.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                key: const Key('ann.deleteAll'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onDeleteAll,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BkSpacing.s24,
                    vertical: BkSpacing.s12,
                  ),
                  child: Text(
                    'Delete all highlights, notes and bookmarks',
                    style: BkText.label.copyWith(color: theme.dim),
                  ),
                ),
              ),
            ),
          if (widget.footer case final footer?) ...[
            const SizedBox(height: BkSpacing.s8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s24),
              child: footer,
            ),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final ReaderTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? theme.text.withValues(alpha: 0.12) : null,
          borderRadius: BorderRadius.circular(BkRadii.button),
        ),
        child: Text(
          label,
          style: BkText.label.copyWith(
            color: selected ? theme.text : theme.dim,
          ),
        ),
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.annotation,
    required this.theme,
    required this.location,
    required this.orphaned,
    required this.onTap,
    this.onDelete,
  });

  final Annotation annotation;
  final ReaderTheme theme;
  final String location;
  final bool orphaned;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final a = annotation;
    final bookmark = a.kind == AnnotationKind.bookmark;
    final bar = bookmark
        ? theme.dim
        : ReaderHighlights.swatch(theme, a.color.name);
    final quote = (a.range.quote ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    final meta = [
      if (bookmark) 'Bookmark',
      location,
      if (orphaned) 'text not found',
    ].join(' · ');
    return GestureDetector(
      key: Key('ann.row.${a.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: BkSpacing.s8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 3, color: bar),
              const SizedBox(width: BkSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      quote.isEmpty ? '…' : quote,
                      maxLines: bookmark ? 2 : 4,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.body.copyWith(
                        color: bookmark ? theme.dim : theme.text,
                      ),
                    ),
                    if (a.note case final note?) ...[
                      const SizedBox(height: BkSpacing.s4),
                      Text(
                        note,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: BkText.bodySmall.copyWith(
                          color: theme.text,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: BkSpacing.s4),
                    Text(meta, style: BkText.label.copyWith(color: theme.dim)),
                  ],
                ),
              ),
              if (onDelete != null)
                Semantics(
                  button: true,
                  label: 'Delete',
                  child: GestureDetector(
                    key: Key('ann.delete.${a.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onDelete,
                    child: SizedBox(
                      width: 44,
                      child: Center(
                        child: Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: theme.dim,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
