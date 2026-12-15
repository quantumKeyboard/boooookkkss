import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../annotations/annotations_sheet.dart'
    show AnnotationFilter, chromeSheetTheme;
import '../annotations/export_footer.dart';
import '../annotations/location.dart';
import '../library/organise.dart' show LibraryChip;
import '../reader/reader_controller.dart';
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
  });

  final Annotation annotation;
  final String location;
  final VoidCallback onTap;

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
