import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotation_delete.dart';
import '../annotations/annotations_sheet.dart'
    show AnnotationFilter, chromeSheetTheme;
import '../annotations/export_footer.dart';
import '../annotations/location.dart';
import '../library/organise.dart' show LibraryChip;
import '../../shell/form_factor.dart';
import '../reader/reader_controller.dart';
import '../reader/reader_providers.dart' show appDatabaseProvider;
import '../reader/reader_screen.dart' show openReader;
import 'notes_logic.dart';
import 'vault_providers.dart';

/// The Notes section: every highlight, note and bookmark of every book, grouped by book. A tap opens the reader there.
class NotesSection extends ConsumerStatefulWidget {
  const NotesSection({super.key, required this.gutter});

  final double gutter;

  /// The search field.
  static const searchKey = Key('vault.notes.search');

  /// The chip of [filter].
  static Key chipKey(AnnotationFilter filter) =>
      Key('vault.notes.chip.${filter.name}');

  /// The first dropdown (shelf, collection or tag) and the second (book).
  static const groupKey = Key('vault.notes.group');
  static const bookKey = Key('vault.notes.book');

  /// A choice in the group dropdown (a [BookGroup.key]).
  static Key groupItemKey(String key) => Key('vault.notes.group.$key');

  /// A choice in the book dropdown.
  static Key bookItemKey(String bookId) => Key('vault.notes.book.$bookId');

  /// The row of annotation [id].
  static Key rowKey(String id) => Key('vault.notes.row.$id');

  /// The heading of book [bookId]'s group.
  static Key headerKey(String bookId) => Key('vault.notes.header.$bookId');

  @override
  ConsumerState<NotesSection> createState() => _NotesSectionState();
}

class _NotesSectionState extends ConsumerState<NotesSection> {
  late final TextEditingController _query;
  String? _message;

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: ref.read(notesQueryProvider));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _open(Annotation a) {
    if (!ref.read(localBookIdsProvider).contains(a.bookId)) {
      setState(() => _message = 'This book is not on this device.');
      return;
    }
    setState(() => _message = null);
    ref.read(readerStartProvider(a.bookId).notifier).set(a.range.start);
    openReader(context, a.bookId);
  }

  @override
  Widget build(BuildContext context) {
    final gutter = widget.gutter;
    final all = ref.watch(allAnnotationsProvider);
    final items = ref.watch(visibleNotesProvider);
    final filter = ref.watch(notesFilterProvider);
    final fixed = ref.watch(fixedLayoutBookIdsProvider);
    final hasAny = (all.value ?? const []).isNotEmpty;
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget body;
    if (all.isLoading && !hasAny) {
      body = const SizedBox.expand();
    } else if (!hasAny) {
      body = const _EmptyNotes();
    } else if (items.isEmpty) {
      body = Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Text(
          'Nothing matches.',
          key: const Key('vault.notes.nomatch'),
          style: BkText.body.copyWith(color: BkColors.textLo),
        ),
      );
    } else {
      body = ListView.builder(
        padding: EdgeInsets.fromLTRB(gutter, 0, gutter, bottom + 24),
        itemCount: items.length + 1,
        itemBuilder: (context, i) => i == items.length
            // At the end of the list, so the floating bars never cover it.
            ? const Padding(
                padding: EdgeInsets.only(top: BkSpacing.s16),
                child: ExportFooter(
                  key: Key('vault.notes.footer'),
                  theme: chromeSheetTheme,
                  scope: ExportScope.books,
                ),
              )
            : switch (items[i]) {
                NoteHeader(:final bookId, :final title, :final count) =>
                  Padding(
                    key: NotesSection.headerKey(bookId),
                    padding: EdgeInsets.zero,
                    child: SectionCaps.section(title, count: '$count'),
                  ),
                NoteRow(:final annotation) => _NoteTile(
                  key: NotesSection.rowKey(annotation.id),
                  annotation: annotation,
                  location: locationLabel(
                    const [],
                    annotation.range.start,
                    fixedLayout: fixed.contains(annotation.bookId),
                  ),
                  onTap: () => _open(annotation),
                  onDelete: () => deleteAnnotationWithUndo(
                    context,
                    ref,
                    annotation,
                    ref.read(appDatabaseProvider).requireValue.annotations,
                    bottomInset:
                        ref.read(formFactorProvider) == FormFactor.phone
                        ? 172
                        : 0,
                  ),
                ),
              },
      );
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasAny) ...[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: TextField(
              key: NotesSection.searchKey,
              controller: _query,
              onChanged: ref.read(notesQueryProvider.notifier).set,
              style: BkText.body.copyWith(color: BkColors.textHi),
              cursorColor: BkColors.textHi,
              decoration: InputDecoration(
                hintText: 'Search notes',
                hintStyle: BkText.body.copyWith(color: BkColors.textLo),
                prefixIcon: const Icon(Icons.search, color: BkColors.textLo),
                filled: true,
                fillColor: BkColors.surface2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(BkRadii.button),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(gutter, BkSpacing.s12, gutter, 0),
            child: _BookFilter(
              groups: ref.watch(notesGroupsProvider),
              group: ref.watch(notesSelectedGroupProvider),
              books: ref.watch(notesBookChoicesProvider),
              bookId: ref.watch(notesSelectedBookProvider),
              onGroup: ref.read(notesGroupProvider.notifier).set,
              onBook: ref.read(notesBookProvider.notifier).set,
            ),
          ),
          SizedBox(
            height: 36 + BkSpacing.s12 * 2,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(
                horizontal: gutter,
                vertical: BkSpacing.s12,
              ),
              children: [
                for (final f in AnnotationFilter.values) ...[
                  LibraryChip(
                    key: NotesSection.chipKey(f),
                    label: switch (f) {
                      AnnotationFilter.all => 'All',
                      AnnotationFilter.highlights => 'Highlights',
                      AnnotationFilter.notes => 'Notes',
                      AnnotationFilter.bookmarks => 'Bookmarks',
                    },
                    selected: f == filter,
                    onTap: () => ref.read(notesFilterProvider.notifier).set(f),
                  ),
                  const SizedBox(width: BkSpacing.s8),
                ],
              ],
            ),
          ),
          if (_message != null)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, BkSpacing.s8),
              child: Text(
                _message!,
                key: const Key('vault.notes.message'),
                style: BkText.bodySmall.copyWith(color: BkColors.textLo),
              ),
            ),
        ],
        Expanded(child: body),
      ],
    );
    return hasAny
        ? Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: column,
            ),
          )
        : column;
  }
}

/// One annotation: a colour dot (a grey one for a bookmark), the quote, the note, where it is.
class _NoteTile extends StatelessWidget {
  const _NoteTile({
    super.key,
    required this.annotation,
    required this.location,
    required this.onTap,
    required this.onDelete,
  });

  final Annotation annotation;
  final String location;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final a = annotation;
    final bookmark = a.kind == AnnotationKind.bookmark;
    final dot = bookmark
        ? BkColors.textLo
        : ReaderHighlights.swatch(chromeSheetTheme, a.color.name);
    final quote = (a.range.quote ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    return Pressable(
      onPressed: onTap,
      semanticLabel: bookmark ? 'Bookmark, $location' : quote,
      builder: (context, s) => Padding(
        padding: const EdgeInsets.symmetric(vertical: BkSpacing.s8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                key: const Key('vault.notes.dot'),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: bookmark ? null : dot,
                  shape: BoxShape.circle,
                  border: bookmark ? Border.all(color: dot, width: 1.5) : null,
                ),
              ),
            ),
            const SizedBox(width: BkSpacing.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bookmark && quote.isEmpty ? 'Bookmark' : quote,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: BkText.body.copyWith(
                      color: bookmark ? BkColors.textLo : BkColors.textHi,
                    ),
                  ),
                  if (a.note case final note?) ...[
                    const SizedBox(height: BkSpacing.s4),
                    Text(
                      note,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: BkText.bodySmall.copyWith(
                        color: BkColors.textHi,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: BkSpacing.s4),
                  Text(
                    location,
                    style: BkText.label.copyWith(color: BkColors.textLo),
                  ),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: 'Delete',
              child: GestureDetector(
                key: Key('vault.notes.delete.${a.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: onDelete,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: BkColors.textLo,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes();

  @override
  Widget build(BuildContext context) => Center(
    key: const Key('vault.notes.empty'),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const OrnamentDivider(icon: OrnamentIcon.bookmark),
          Text(
            'Highlights, notes and bookmarks from every book show up here.',
            textAlign: TextAlign.center,
            style: BkText.body.copyWith(color: BkColors.textLo),
          ),
        ],
      ),
    ),
  );
}

/// The two dropdowns above the chips: a shelf, collection or tag, then a book (of that group when one is chosen).
/// Choosing nothing in both shows every book's notes.
class _BookFilter extends StatelessWidget {
  const _BookFilter({
    required this.groups,
    required this.group,
    required this.books,
    required this.bookId,
    required this.onGroup,
    required this.onBook,
  });

  final List<BookGroup> groups;
  final BookGroup? group;
  final List<({String id, String title})> books;
  final String? bookId;
  final ValueChanged<String?> onGroup;
  final ValueChanged<String?> onBook;

  static const _none = '';

  @override
  Widget build(BuildContext context) {
    PopupMenuItem<String> heading(String text) => PopupMenuItem<String>(
      enabled: false,
      height: 32,
      child: Text(
        text,
        style: BkText.sectionCaps.copyWith(color: BkColors.textLo),
      ),
    );
    PopupMenuItem<String> choice(Key key, String value, String text, bool on) =>
        PopupMenuItem<String>(
          key: key,
          value: value,
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BkText.body.copyWith(
              color: on ? BkColors.teal : BkColors.textHi,
            ),
          ),
        );

    final groupItems = <PopupMenuEntry<String>>[
      choice(
        NotesSection.groupItemKey('all'),
        _none,
        'All shelves, collections and tags',
        group == null,
      ),
      for (final (kind, label) in const [
        (BookGroupKind.shelf, 'Shelves'),
        (BookGroupKind.collection, 'Collections'),
        (BookGroupKind.tag, 'Tags'),
      ])
        if (groups.any((g) => g.kind == kind)) ...[
          const PopupMenuDivider(),
          heading(label),
          for (final g in groups.where((g) => g.kind == kind))
            choice(
              NotesSection.groupItemKey(g.key),
              g.key,
              g.title,
              g.key == group?.key,
            ),
        ],
    ];
    final bookItems = <PopupMenuEntry<String>>[
      choice(
        NotesSection.bookItemKey('all'),
        _none,
        group == null ? 'All books' : 'All books in ${group!.title}',
        bookId == null,
      ),
      for (final b in books)
        choice(NotesSection.bookItemKey(b.id), b.id, b.title, b.id == bookId),
    ];
    final bookTitle = bookId == null
        ? null
        : books.where((b) => b.id == bookId).firstOrNull?.title;
    return Row(
      children: [
        Expanded(
          flex: 6,
          child: _Dropdown(
            key: NotesSection.groupKey,
            label: group?.title ?? 'Shelf, collection, tag',
            active: group != null,
            items: groupItems,
            onSelected: (v) => onGroup(v.isEmpty ? null : v),
          ),
        ),
        const SizedBox(width: BkSpacing.s8),
        Expanded(
          flex: 5,
          child: _Dropdown(
            key: NotesSection.bookKey,
            label: bookTitle ?? 'All books',
            active: bookTitle != null,
            items: bookItems,
            onSelected: (v) => onBook(v.isEmpty ? null : v),
          ),
        ),
      ],
    );
  }
}

/// A field that opens a menu on tap: the current choice and a chevron.
class _Dropdown extends StatelessWidget {
  const _Dropdown({
    super.key,
    required this.label,
    required this.active,
    required this.items,
    required this.onSelected,
  });

  final String label;
  final bool active;
  final List<PopupMenuEntry<String>> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: label,
      color: BkColors.surface2,
      constraints: const BoxConstraints(maxWidth: 360, maxHeight: 420),
      onSelected: onSelected,
      itemBuilder: (context) => items,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: BkSpacing.s12),
        decoration: BoxDecoration(
          color: BkColors.surface2,
          borderRadius: BorderRadius.circular(BkRadii.button),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BkText.body.copyWith(
                  color: active ? BkColors.textHi : BkColors.textLo,
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down, size: 22, color: BkColors.textLo),
          ],
        ),
      ),
    );
  }
}
